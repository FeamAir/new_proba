package com.owlightgames.cascado.inappupdate;

import android.app.Activity;
import android.content.Intent;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.android.play.core.appupdate.AppUpdateInfo;
import com.google.android.play.core.appupdate.AppUpdateManager;
import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
import com.google.android.play.core.appupdate.AppUpdateOptions;
import com.google.android.play.core.install.InstallState;
import com.google.android.play.core.install.InstallStateUpdatedListener;
import com.google.android.play.core.install.model.AppUpdateType;
import com.google.android.play.core.install.model.InstallStatus;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

/**
 * Cascado 0.24: Google Play In-App Updates для Godot (Android-плагин v2).
 *
 * Из GDScript (scripts/app_update.gd) синглтон "CascadoInAppUpdate":
 *   checkForUpdate()  -> сигнал update_info(availability, version_code, priority, staleness_days,
 *                        flexible_allowed, immediate_allowed, install_status)
 *                        или update_check_failed(message) — Play нет / нет сети / приложение не из Play.
 *   startFlexible()   -> фоновая загрузка (сигналы install_state, update_downloaded, update_flow_result)
 *   startImmediate()  -> полноэкранное обновление Google Play (срочные исправления, приоритет >= 4)
 *   completeUpdate()  -> установить скачанное обновление и перезапустить игру
 *
 * Любая ошибка ловится и превращается в сигнал: игра не должна падать или зависать из-за Play.
 * Никаких разрешений плагин не добавляет.
 */
public class InAppUpdatePlugin extends GodotPlugin {
    private static final String TAG = "CascadoInAppUpdate";
    private static final int REQUEST_FLEXIBLE = 24101;
    private static final int REQUEST_IMMEDIATE = 24102;

    private AppUpdateManager manager;
    private boolean listening = false;
    private boolean checkedOnce = false;

    private final InstallStateUpdatedListener listener = new InstallStateUpdatedListener() {
        @Override
        public void onStateUpdate(@NonNull InstallState state) {
            int status = state.installStatus();
            int percent = 0;
            long total = state.totalBytesToDownload();
            if (total > 0) {
                percent = (int) Math.min(100L, state.bytesDownloaded() * 100L / total);
            }
            emitSafe("install_state", status, percent);
            if (status == InstallStatus.DOWNLOADED) {
                emitSafe("update_downloaded");
            }
        }
    };

    public InAppUpdatePlugin(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "CascadoInAppUpdate";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("update_info", Integer.class, Integer.class, Integer.class, Integer.class,
                Boolean.class, Boolean.class, Integer.class));
        s.add(new SignalInfo("update_check_failed", String.class));
        s.add(new SignalInfo("install_state", Integer.class, Integer.class));
        s.add(new SignalInfo("update_downloaded"));
        s.add(new SignalInfo("update_flow_result", String.class, Integer.class));
        s.add(new SignalInfo("update_failed", String.class));
        return s;
    }

    private void emitSafe(String name, Object... args) {
        try {
            emitSignal(name, args);
        } catch (Throwable t) {
            Log.w(TAG, "emit " + name, t);
        }
    }

    private AppUpdateManager manager() {
        if (manager == null) {
            Activity a = getActivity();
            if (a == null) {
                return null;
            }
            manager = AppUpdateManagerFactory.create(a.getApplicationContext());
        }
        return manager;
    }

    private void listen() {
        AppUpdateManager m = manager();
        if (m != null && !listening) {
            m.registerListener(listener);
            listening = true;
        }
    }

    /** Есть ли обновление в Google Play. Ответ — сигнал update_info или update_check_failed. */
    @UsedByGodot
    public void checkForUpdate() {
        runOnUiThread(() -> {
            try {
                AppUpdateManager m = manager();
                if (m == null) {
                    emitSafe("update_check_failed", "no activity");
                    return;
                }
                checkedOnce = true;
                m.getAppUpdateInfo()
                        .addOnSuccessListener(info -> {
                            try {
                                Integer stale = info.clientVersionStalenessDays();
                                emitSafe("update_info",
                                        info.updateAvailability(),
                                        info.availableVersionCode(),
                                        info.updatePriority(),
                                        stale == null ? -1 : stale,
                                        info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE),
                                        info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE),
                                        info.installStatus());
                            } catch (Throwable t) {
                                emitSafe("update_check_failed", String.valueOf(t));
                            }
                        })
                        .addOnFailureListener(e -> emitSafe("update_check_failed", String.valueOf(e)));
            } catch (Throwable t) {
                emitSafe("update_check_failed", String.valueOf(t));
            }
        });
    }

    /** Гибкое обновление: окно Google Play «Обновить?», затем загрузка в фоне. */
    @UsedByGodot
    public void startFlexible() {
        start(AppUpdateType.FLEXIBLE, REQUEST_FLEXIBLE);
    }

    /** Срочное (полноэкранное) обновление Google Play. */
    @UsedByGodot
    public void startImmediate() {
        start(AppUpdateType.IMMEDIATE, REQUEST_IMMEDIATE);
    }

    private void start(final int type, final int request) {
        runOnUiThread(() -> {
            try {
                final AppUpdateManager m = manager();
                final Activity a = getActivity();
                if (m == null || a == null) {
                    emitSafe("update_failed", "no activity");
                    return;
                }
                if (type == AppUpdateType.FLEXIBLE) {
                    listen();
                }
                // AppUpdateInfo годится для одного запуска — берём свежий.
                m.getAppUpdateInfo()
                        .addOnSuccessListener(info -> {
                            try {
                                AppUpdateOptions opt = AppUpdateOptions.defaultOptions(type);
                                if (!info.isUpdateTypeAllowed(opt)) {
                                    emitSafe("update_failed", "type not allowed");
                                    return;
                                }
                                if (!m.startUpdateFlowForResult(info, a, opt, request)) {
                                    emitSafe("update_failed", "flow not started");
                                }
                            } catch (Throwable t) {
                                emitSafe("update_failed", String.valueOf(t));
                            }
                        })
                        .addOnFailureListener(e -> emitSafe("update_failed", String.valueOf(e)));
            } catch (Throwable t) {
                emitSafe("update_failed", String.valueOf(t));
            }
        });
    }

    /** Установить скачанное (гибкое) обновление: Google Play перезапустит игру. */
    @UsedByGodot
    public void completeUpdate() {
        runOnUiThread(() -> {
            try {
                AppUpdateManager m = manager();
                if (m != null) {
                    m.completeUpdate().addOnFailureListener(e -> emitSafe("update_failed", String.valueOf(e)));
                }
            } catch (Throwable t) {
                emitSafe("update_failed", String.valueOf(t));
            }
        });
    }

    @Override
    public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode == REQUEST_FLEXIBLE) {
            emitSafe("update_flow_result", "flexible", resultCode);
        } else if (requestCode == REQUEST_IMMEDIATE) {
            emitSafe("update_flow_result", "immediate", resultCode);
        }
    }

    /** Возврат в игру: свежие сведения (скачано ли обновление, не прервано ли срочное). */
    @Override
    public void onMainResume() {
        if (checkedOnce) {
            checkForUpdate();
        }
    }

    @Override
    public void onMainDestroy() {
        try {
            if (manager != null && listening) {
                manager.unregisterListener(listener);
                listening = false;
            }
        } catch (Throwable t) {
            Log.w(TAG, "unregister", t);
        }
    }
}
