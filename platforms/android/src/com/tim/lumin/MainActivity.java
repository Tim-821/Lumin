package com.tim.lumin;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.res.AssetManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

public class MainActivity extends Activity {
    private static final int PORT = 2292;
    private static final int REQ_MEDIA_PERMS = 1001;
    private static final int REQ_FILE_CHOOSER = 1002;
    private static final String UI_VERSION = "0.2.0-2";

    private WebView webView;
    private Process engineProcess;
    private ValueCallback<Uri[]> filePathCallback;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        Window win = getWindow();
        win.setStatusBarColor(Color.TRANSPARENT);
        win.setNavigationBarColor(Color.TRANSPARENT);
        if (Build.VERSION.SDK_INT >= 29) {
            win.setNavigationBarContrastEnforced(false);
        }
        win.getDecorView().setSystemUiVisibility(
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
        );

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.parseColor("#0B0C10"));

        webView = new WebView(this);
        webView.setBackgroundColor(Color.parseColor("#0B0C10"));
        WebSettings ws = webView.getSettings();
        ws.setJavaScriptEnabled(true);
        ws.setDomStorageEnabled(true);
        ws.setDatabaseEnabled(true);
        ws.setAllowFileAccess(true);
        ws.setMediaPlaybackRequiresUserGesture(false);
        ws.setMixedContentMode(WebSettings.MIXED_CONTENT_ALWAYS_ALLOW);

        webView.setWebViewClient(new WebViewClient());
        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onShowFileChooser(
                WebView view,
                ValueCallback<Uri[]> callback,
                FileChooserParams params
            ) {
                if (filePathCallback != null) {
                    filePathCallback.onReceiveValue(null);
                }
                filePathCallback = callback;
                Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("*/*");
                intent.putExtra(Intent.EXTRA_MIME_TYPES, new String[]{"image/*", "video/*"});
                intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
                startActivityForResult(Intent.createChooser(intent, "选择照片或视频"), REQ_FILE_CHOOSER);
                return true;
            }
        });

        root.addView(webView, new FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT
        ));
        setContentView(root);

        showLoadingHtml("正在启动流明本地引擎…");
        requestMediaPermissionsIfNeeded();
        startEngineAsync();
    }

    private void showLoadingHtml(String text) {
        String html = "<!doctype html><html><body style='margin:0;height:100vh;background:#0b0c10;"
            + "color:#f5f5f7;font-family:sans-serif;display:flex;align-items:center;justify-content:center;'>"
            + "<div style='text-align:center'><div style='font-size:20px;font-weight:600;margin-bottom:8px'>流明 · LUMIN</div>"
            + "<div style='font-size:13px;opacity:.65'>" + text + "</div></div></body></html>";
        webView.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null);
    }

    private void requestMediaPermissionsIfNeeded() {
        List<String> needed = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 33) {
            if (checkSelfPermission(Manifest.permission.READ_MEDIA_IMAGES) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.READ_MEDIA_IMAGES);
            }
            if (checkSelfPermission(Manifest.permission.READ_MEDIA_VIDEO) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.READ_MEDIA_VIDEO);
            }
            if (checkSelfPermission(Manifest.permission.ACCESS_MEDIA_LOCATION) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.ACCESS_MEDIA_LOCATION);
            }
        } else {
            if (checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.READ_EXTERNAL_STORAGE);
            }
        }
        if (!needed.isEmpty()) {
            requestPermissions(needed.toArray(new String[0]), REQ_MEDIA_PERMS);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_MEDIA_PERMS) {
            triggerScanAsync();
        }
    }

    private void startEngineAsync() {
        new Thread(() -> {
            try {
                File uiDir = new File(getFilesDir(), "ui");
                File marker = new File(getFilesDir(), ".ui_version_" + UI_VERSION);
                if (!marker.exists() || !uiDir.exists()) {
                    deleteRecursive(uiDir);
                    copyAssetDir(getAssets(), "ui", uiDir);
                    marker.createNewFile();
                }

                File dataDir = new File(getFilesDir(), "data");
                if (!dataDir.exists()) dataDir.mkdirs();

                if (!checkHealth()) {
                    String binPath = getApplicationInfo().nativeLibraryDir + "/liblumin.so";
                    File bin = new File(binPath);
                    if (!bin.exists()) {
                        runOnUiThread(() -> showLoadingHtml("未找到内置引擎：" + binPath));
                        return;
                    }
                    bin.setExecutable(true, false);

                    ProcessBuilder pb = new ProcessBuilder(binPath);
                    Map<String, String> env = pb.environment();
                    env.put("LUMIN_PORT", String.valueOf(PORT));
                    env.put("LUMIN_DATA_DIR", dataDir.getAbsolutePath());
                    env.put("LUMIN_UI_DIR", uiDir.getAbsolutePath());
                    env.put("LUMIN_DEFAULT_SCAN_DIR", "/storage/emulated/0/DCIM:/storage/emulated/0/Pictures");
                    env.put("LUMIN_DEVICE_NAME", "Android 手机");
                    pb.redirectErrorStream(true);
                    engineProcess = pb.start();
                }

                boolean ready = false;
                for (int i = 0; i < 40; i++) {
                    if (checkHealth()) {
                        ready = true;
                        break;
                    }
                    Thread.sleep(150);
                }

                final boolean ok = ready;
                runOnUiThread(() -> {
                    if (ok) {
                        webView.loadUrl("http://127.0.0.1:" + PORT);
                        triggerScanAsync();
                    } else {
                        showLoadingHtml("本地引擎启动超时，请重新打开流明。");
                    }
                });
            } catch (Exception e) {
                final String msg = e.getClass().getSimpleName() + ": " + e.getMessage();
                runOnUiThread(() -> showLoadingHtml("启动异常：" + msg));
            }
        }).start();
    }

    private boolean checkHealth() {
        HttpURLConnection conn = null;
        try {
            URL url = new URL("http://127.0.0.1:" + PORT + "/api/health");
            conn = (HttpURLConnection) url.openConnection();
            conn.setConnectTimeout(400);
            conn.setReadTimeout(400);
            conn.setRequestMethod("GET");
            return conn.getResponseCode() == 200;
        } catch (Exception ignored) {
            return false;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private void triggerScanAsync() {
        new Thread(() -> {
            HttpURLConnection conn = null;
            try {
                URL url = new URL("http://127.0.0.1:" + PORT + "/api/scan");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(800);
                conn.setReadTimeout(800);
                conn.getResponseCode();
            } catch (Exception ignored) {
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }

    private void copyAssetDir(AssetManager am, String assetPath, File outDir) throws Exception {
        String[] children = am.list(assetPath);
        if (children == null || children.length == 0) {
            File parent = outDir.getParentFile();
            if (parent != null && !parent.exists()) parent.mkdirs();
            try (InputStream in = am.open(assetPath); OutputStream out = new FileOutputStream(outDir)) {
                byte[] buf = new byte[8192];
                int n;
                while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            }
            return;
        }
        if (!outDir.exists()) outDir.mkdirs();
        for (String name : children) {
            copyAssetDir(am, assetPath + "/" + name, new File(outDir, name));
        }
    }

    private void deleteRecursive(File f) {
        if (f == null || !f.exists()) return;
        if (f.isDirectory()) {
            File[] kids = f.listFiles();
            if (kids != null) {
                for (File k : kids) deleteRecursive(k);
            }
        }
        f.delete();
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_FILE_CHOOSER && filePathCallback != null) {
            Uri[] results = null;
            if (resultCode == RESULT_OK && data != null) {
                if (data.getClipData() != null) {
                    int count = data.getClipData().getItemCount();
                    results = new Uri[count];
                    for (int i = 0; i < count; i++) {
                        results[i] = data.getClipData().getItemAt(i).getUri();
                    }
                } else if (data.getData() != null) {
                    results = new Uri[]{data.getData()};
                }
            }
            filePathCallback.onReceiveValue(results);
            filePathCallback = null;
        }
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            super.onBackPressed();
        }
    }

    @Override
    protected void onDestroy() {
        if (engineProcess != null) {
            engineProcess.destroy();
            engineProcess = null;
        }
        super.onDestroy();
    }
}
