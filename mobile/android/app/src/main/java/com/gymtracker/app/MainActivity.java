package com.gymtracker.app;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkInfo;
import android.net.NetworkRequest;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

import java.io.ByteArrayOutputStream;
import java.util.TimeZone;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodChannel;

public final class MainActivity extends FlutterActivity {
    private static final String CONNECTIVITY_EVENT_CHANNEL = "com.gymtracker.app/connectivity";
    private static final String CONNECTIVITY_METHOD_CHANNEL = "com.gymtracker.app/connectivity_status";
    private static final String IMAGE_ENCODER_CHANNEL = "com.gymtracker.app/image_encoder";
    private static final String DEVICE_TIMEZONE_CHANNEL = "com.gymtracker.app/device_timezone";

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    @Nullable
    private ConnectivityManager connectivityManager;
    @Nullable
    private ConnectivityManager.NetworkCallback networkCallback;
    @Nullable
    private EventChannel.EventSink connectivitySink;

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);

        connectivityManager = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), DEVICE_TIMEZONE_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("getTimeZone".equals(call.method)) {
                        result.success(TimeZone.getDefault().getID());
                    } else {
                        result.notImplemented();
                    }
                });

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CONNECTIVITY_METHOD_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("isOnline".equals(call.method)) {
                        result.success(isNetworkAvailable());
                    } else {
                        result.notImplemented();
                    }
                });

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), IMAGE_ENCODER_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("compressToWebp".equals(call.method)) {
                        byte[] inputBytes = call.argument("bytes");
                        Integer maxDimArg = call.argument("maxDimension");
                        Integer qualityArg = call.argument("quality");
                        int maxDimension = maxDimArg != null ? Math.max(64, Math.min(maxDimArg, 1024)) : 512;
                        int quality = qualityArg != null ? Math.max(30, Math.min(qualityArg, 95)) : 78;
                        if (inputBytes == null || inputBytes.length == 0) {
                            result.error("INVALID_IMAGE", "Image bytes are required.", null);
                            return;
                        }
                        try {
                            byte[] encoded = compressToWebp(inputBytes, maxDimension, quality);
                            if (encoded == null) {
                                result.error("DECODE_FAILED", "Could not decode image.", null);
                                return;
                            }
                            result.success(encoded);
                        } catch (RuntimeException error) {
                            result.error("ENCODE_FAILED", error.getMessage(), null);
                        }
                    } else {
                        result.notImplemented();
                    }
                });

        new EventChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CONNECTIVITY_EVENT_CHANNEL)
                .setStreamHandler(new EventChannel.StreamHandler() {
                    @Override
                    public void onListen(@Nullable Object arguments, @NonNull EventChannel.EventSink events) {
                        unregisterNetworkCallback();
                        connectivitySink = events;
                        events.success(isNetworkAvailable());

                        if (connectivityManager == null) {
                            return;
                        }

                        ConnectivityManager.NetworkCallback callback = new ConnectivityManager.NetworkCallback() {
                            @Override
                            public void onAvailable(@NonNull Network network) {
                                postConnectivityState();
                            }

                            @Override
                            public void onCapabilitiesChanged(
                                    @NonNull Network network,
                                    @NonNull NetworkCapabilities networkCapabilities
                            ) {
                                postConnectivityState();
                            }

                            @Override
                            public void onLost(@NonNull Network network) {
                                postConnectivityState();
                            }

                            @Override
                            public void onUnavailable() {
                                postConnectivityState();
                            }
                        };

                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                                connectivityManager.registerDefaultNetworkCallback(callback);
                            } else {
                                NetworkRequest request = new NetworkRequest.Builder()
                                        .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                                        .build();
                                connectivityManager.registerNetworkCallback(request, callback);
                            }
                            networkCallback = callback;
                        } catch (RuntimeException ignored) {
                            // Fall back to explicit status checks if callback registration fails.
                        }
                    }

                    @Override
                    public void onCancel(@Nullable Object arguments) {
                        connectivitySink = null;
                        unregisterNetworkCallback();
                    }
                });
    }

    @Override
    protected void onDestroy() {
        connectivitySink = null;
        unregisterNetworkCallback();
        super.onDestroy();
    }

    private void postConnectivityState() {
        mainHandler.post(() -> {
            EventChannel.EventSink sink = connectivitySink;
            if (sink != null) {
                sink.success(isNetworkAvailable());
            }
        });
    }

    private void unregisterNetworkCallback() {
        if (connectivityManager != null && networkCallback != null) {
            try {
                connectivityManager.unregisterNetworkCallback(networkCallback);
            } catch (IllegalArgumentException ignored) {
                // Already unregistered.
            }
            networkCallback = null;
        }
    }

    @SuppressWarnings("deprecation")
    private boolean isNetworkAvailable() {
        if (connectivityManager == null) {
            return true;
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Network activeNetwork = connectivityManager.getActiveNetwork();
            if (activeNetwork == null) {
                return false;
            }
            NetworkCapabilities capabilities = connectivityManager.getNetworkCapabilities(activeNetwork);
            if (capabilities == null) {
                return false;
            }
            return capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET);
        }
        NetworkInfo activeInfo = connectivityManager.getActiveNetworkInfo();
        return activeInfo != null && activeInfo.isConnected();
    }

    @Nullable
    @SuppressWarnings("deprecation")
    private byte[] compressToWebp(@NonNull byte[] inputBytes, int maxDimension, int quality) {
        Bitmap decoded = BitmapFactory.decodeByteArray(inputBytes, 0, inputBytes.length);
        if (decoded == null) {
            return null;
        }
        Bitmap target = decoded;
        try {
            int width = decoded.getWidth();
            int height = decoded.getHeight();
            int longest = Math.max(width, height);
            if (longest > maxDimension && longest > 0) {
                float scale = (float) maxDimension / (float) longest;
                int newWidth = Math.max(1, Math.round(width * scale));
                int newHeight = Math.max(1, Math.round(height * scale));
                target = Bitmap.createScaledBitmap(decoded, newWidth, newHeight, true);
            }

            ByteArrayOutputStream output = new ByteArrayOutputStream();
            Bitmap.CompressFormat format = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
                    ? Bitmap.CompressFormat.WEBP_LOSSY
                    : Bitmap.CompressFormat.WEBP;
            boolean ok = target.compress(format, quality, output);
            return ok ? output.toByteArray() : null;
        } finally {
            if (target != decoded) {
                target.recycle();
            }
            decoded.recycle();
        }
    }
}
