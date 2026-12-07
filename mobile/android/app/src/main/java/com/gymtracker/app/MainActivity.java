package com.gymtracker.app;

import android.content.Context;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkInfo;
import android.net.NetworkRequest;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodChannel;

public final class MainActivity extends FlutterActivity {
    private static final String CONNECTIVITY_EVENT_CHANNEL = "com.gymtracker.app/connectivity";
    private static final String CONNECTIVITY_METHOD_CHANNEL = "com.gymtracker.app/connectivity_status";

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

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CONNECTIVITY_METHOD_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("isOnline".equals(call.method)) {
                        result.success(isNetworkAvailable());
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
}
