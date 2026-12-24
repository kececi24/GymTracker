"""VM-side helper invoked over SSH by deploy-staging-api.ps1."""

import fcntl
import http.client
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import time
import urllib.request
from datetime import datetime, timezone


API = "gymvia-api-local"
POSTGRES = "gymvia-postgres-local"
DATABASE = "gymtracker"
DB_ADMIN = "gymvia_admin"
LOOPBACK = "http://127.0.0.1:8080"
BACKUP_DIR = Path("/var/backups/gymvia")


def docker(*args, stdin=None, stdout=subprocess.PIPE):
    # Docker error output can contain configuration values. Report only the action.
    result = subprocess.run(
        ["docker", *args], stdin=stdin, stdout=stdout, stderr=subprocess.PIPE, text=True
    )
    if result.returncode:
        raise RuntimeError(f"Docker {args[0]} failed (exit {result.returncode}).")
    return result.stdout.strip() if result.stdout is not None else None


def inspect(kind, name):
    return json.loads(docker(kind, "inspect", name))[0]


class DockerConnection(http.client.HTTPConnection):
    def connect(self):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(30)
        self.sock.connect("/var/run/docker.sock")


def create_candidate(current, old_image, image, name):
    config = current["Config"].copy()
    # Apply the new image defaults where the existing container had no override.
    for field in ("Cmd", "Entrypoint", "User", "WorkingDir", "ExposedPorts",
                  "Volumes", "Healthcheck", "StopSignal", "Labels"):
        if config.get(field) == old_image["Config"].get(field):
            config.pop(field, None)
    image_env = set(old_image["Config"].get("Env") or [])
    config["Env"] = [entry for entry in config["Env"] if entry not in image_env]
    if "Database__MigrateOnStartup=true" not in config["Env"]:
        config["Env"].append("Database__MigrateOnStartup=true")
    if config.get("Hostname") == current["Id"][:12]:
        config.pop("Hostname")
    config.update(Image=image["Id"], HostConfig=current["HostConfig"])

    connection = DockerConnection("localhost")
    try:
        connection.request("POST", f"/containers/create?name={name}", body=json.dumps(config),
                           headers={"Content-Type": "application/json"})
        response = connection.getresponse()
        body = response.read()
        if response.status != 201:
            raise RuntimeError(f"Docker could not create the candidate (HTTP {response.status}).")
        return json.loads(body)["Id"]
    finally:
        connection.close()


def healthy():
    try:
        with urllib.request.urlopen(f"{LOOPBACK}/health", timeout=3) as response:
            return response.status == 200 and json.load(response).get("status") == "ok"
    except (OSError, ValueError):
        return False


def backup_database(destination):
    BACKUP_DIR.mkdir(mode=0o700, exist_ok=True)
    partial = destination.with_suffix(".partial")
    try:
        with partial.open("xb") as archive:
            docker("exec", POSTGRES, "pg_dump", "-U", DB_ADMIN, "-d", DATABASE, "-Fc",
                   stdout=archive)
        with partial.open("rb") as archive:
            docker("exec", "-i", POSTGRES, "pg_restore", "--list", stdin=archive,
                   stdout=subprocess.DEVNULL)
        partial.rename(destination)
    finally:
        partial.unlink(missing_ok=True)
    print(f"Database backup verified: {destination}")


def deploy(archive, revision):
    current = inspect("container", API)
    if not current["State"]["Running"] or not healthy():
        raise RuntimeError(f"{API} must be running and healthy before deployment.")
    settings = dict(entry.split("=", 1) for entry in current["Config"]["Env"])
    if settings.get("Database__MigrateOnStartup", "").lower() != "true":
        raise RuntimeError("The staging API must have Database__MigrateOnStartup enabled.")
    connection_string = settings.get("ConnectionStrings__GymTracker", "")
    if not re.search(r"(?:^|;)Database=gymtracker(?:;|$)", connection_string, re.I):
        raise RuntimeError("The API database does not match the staging backup target.")
    host_config = current["HostConfig"]
    if host_config["PortBindings"] != {"8080/tcp": [{"HostIp": "127.0.0.1", "HostPort": "8080"}]}:
        raise RuntimeError("The staging API must publish port 8080 on loopback.")
    networks = current["NetworkSettings"]["Networks"]
    if set(networks) != {host_config["NetworkMode"]} or any(
        net.get("Aliases") or net.get("IPAMConfig") for net in networks.values()
    ):
        raise RuntimeError("The API has a custom network attachment that needs manual deployment.")
    if not inspect("container", POSTGRES)["State"]["Running"]:
        raise RuntimeError(f"{POSTGRES} must be running before deployment.")

    old_image = inspect("image", current["Image"])
    if (old_image["Config"].get("Labels") or {}).get("org.opencontainers.image.revision") == revision:
        print(f"The healthy staging API is already running {revision}.")
        return

    docker("load", "-i", archive)
    image = inspect("image", f"gymvia-api:staging-{revision}")
    if (image["Config"].get("Labels") or {}).get("org.opencontainers.image.revision") != revision:
        raise RuntimeError("The loaded API image label does not match the requested revision.")

    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    suffix = f"{revision[:12]}-{stamp}"
    backup = f"{API}-before-{suffix}"
    dump = BACKUP_DIR / f"{DATABASE}-before-{suffix}.dump"
    candidate = create_candidate(current, old_image, image, f"{API}-candidate-{suffix}")
    renamed = False
    start_attempted = False
    try:
        docker("stop", current["Id"])
        backup_database(dump)
        docker("rename", current["Id"], backup)
        renamed = True
        docker("rename", candidate, API)
        start_attempted = True
        docker("start", candidate)

        deadline = time.monotonic() + 120
        while not healthy():
            if time.monotonic() >= deadline:
                raise RuntimeError("The replacement API did not become healthy within 120 seconds.")
            time.sleep(2)
        print("API is healthy after startup migrations.")
        print(f"Previous API container: {backup}")
    except Exception:
        if start_attempted:
            # Startup can apply schema changes before the health endpoint is ready.
            docker("stop", candidate)
            print(f"Inspect docker logs {API} and migration history before restoring {backup}.",
                  file=sys.stderr)
            print(f"Pre-migration backup: {dump}", file=sys.stderr)
        else:
            docker("rm", candidate)
            if renamed:
                docker("rename", current["Id"], API)
            if not inspect("container", current["Id"])["State"]["Running"]:
                docker("start", current["Id"])
            print("Previous API is running. The replacement never started.", file=sys.stderr)
        raise


if __name__ == "__main__":
    try:
        archive, revision = sys.argv[1:]
        if not re.fullmatch(r"[a-f0-9]{40}", revision):
            raise RuntimeError("Expected a full Git revision.")
        os.umask(0o077)
        with open("/run/lock/gymvia-api-deploy.lock", "a", encoding="utf-8") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                raise RuntimeError("Another GymVia API deployment is running.") from None
            deploy(archive, revision)
    except (RuntimeError, OSError, ValueError) as error:
        print(f"Deployment failed: {error}", file=sys.stderr)
        sys.exit(1)
