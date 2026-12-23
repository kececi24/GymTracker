FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /source
COPY backend/GymTracker.Api/GymTracker.Api.csproj backend/GymTracker.Api/
RUN dotnet restore backend/GymTracker.Api/GymTracker.Api.csproj
COPY backend/GymTracker.Api/ backend/GymTracker.Api/
RUN dotnet publish backend/GymTracker.Api/GymTracker.Api.csproj --configuration Release --no-restore --output /app

FROM mcr.microsoft.com/dotnet/aspnet:10.0
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
# Apply Ubuntu security updates from the base image at build time. The CI
# image scan fails on HIGH/CRITICAL findings, and floating base images can lag
# behind the Ubuntu security archive.
ARG APT_GET_OPTIONS=""
RUN apt-get $APT_GET_OPTIONS update \
    && apt-get $APT_GET_OPTIONS upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /app .
USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "GymTracker.Api.dll"]
