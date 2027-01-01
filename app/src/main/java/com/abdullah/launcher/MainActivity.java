package com.abdullah.launcher;

import android.animation.ObjectAnimator;
import android.animation.ValueAnimator;
import android.app.Activity;
import android.app.WallpaperManager;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Outline;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.MediaStore;
import android.provider.Settings;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.view.WindowManager;
import android.view.animation.DecelerateInterpolator;
import android.view.animation.OvershootInterpolator;
import android.widget.BaseAdapter;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.GridLayout;
import android.widget.GridView;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Date;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

public class MainActivity extends Activity {
    private static final int COLS = 4;
    private static final int ROWS = 6;
    private static final int PER_PAGE = COLS * ROWS;

    private final List<AppInfo> apps = new ArrayList<>();
    private final List<AppInfo> dockApps = new ArrayList<>();
    private final Map<String, Drawable> iconCache = new HashMap<>();
    private final Handler handler = new Handler(Looper.getMainLooper());

    private FrameLayout root;
    private FrameLayout pagesHost;
    private LinearLayout pagesStrip;
    private LinearLayout dots;
    private LinearLayout dock;
    private LinearLayout drawer;
    private LinearLayout editBar;
    private FrameLayout launchOverlay;
    private ImageView launchIcon;
    private TextView clockView;
    private TextView dateView;
    private GridView drawerGrid;
    private DrawerAdapter drawerAdapter;

    private int currentPage = 0;
    private int pageCount = 1;
    private boolean drawerOpen = false;
    private boolean editMode = false;
    private boolean launching = false;
    private int iconSizeDp = 62;
    private int iconRadiusDp = 16;

    private float downX, downY;
    private boolean draggingPage = false;
    private boolean gestureHandled = false;
    private float dragStartTranslation = 0f;
    private long suppressClickUntil = 0;

    private BroadcastReceiver packageReceiver;

    static class AppInfo {
        String label, pkg, cls;
        AppInfo(String l, String p, String c) { label = l; pkg = p; cls = c; }
        String key() { return pkg + "/" + cls; }
    }

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WALLPAPER);
        getWindow().setStatusBarColor(Color.TRANSPARENT);
        getWindow().setNavigationBarColor(Color.TRANSPARENT);
        getWindow().getDecorView().setSystemUiVisibility(
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        SharedPreferences prefs = getSharedPreferences("launcher", MODE_PRIVATE);
        iconSizeDp = prefs.getInt("iconSize", 62);
        iconRadiusDp = prefs.getInt("iconRadius", 16);
        buildUi();
        loadApps();
        buildHome();
        buildDock();
        startClock();
        registerPackageReceiver();
    }

    @Override protected void onResume() {
        super.onResume();
        if (launchOverlay != null && launchOverlay.getVisibility() == View.VISIBLE) {
            launchOverlay.animate().alpha(0f).setDuration(260)
                    .withEndAction(() -> {
                        launchOverlay.setVisibility(View.GONE);
                        launching = false;
                    }).start();
            if (launchIcon != null) {
                launchIcon.animate().scaleX(0.35f).scaleY(0.35f).alpha(0f)
                        .setDuration(260).start();
            }
        } else {
            launching = false;
        }
    }

    @Override protected void onDestroy() {
        if (packageReceiver != null) {
            try { unregisterReceiver(packageReceiver); } catch (Exception ignored) {}
        }
        handler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    @Override public void onBackPressed() {
        if (drawerOpen) { closeDrawer(); return; }
        if (editMode) { setEditMode(false); return; }
        // Home screen: back does nothing.
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        if (drawerOpen) closeDrawer();
        if (editMode) setEditMode(false);
        goToPage(0, true);
    }

    // ---------- UI construction ----------

    private void buildUi() {
        root = new FrameLayout(this);
        root.setBackgroundColor(Color.TRANSPARENT);

        // Dynamic Island style pill
        TextView island = new TextView(this);
        island.setText("●  Yume");
        island.setTextColor(Color.WHITE);
        island.setTextSize(12);
        island.setGravity(Gravity.CENTER);
        island.setBackground(rounded(Color.BLACK, 99));
        FrameLayout.LayoutParams islandLp = new FrameLayout.LayoutParams(dp(118), dp(30), Gravity.TOP | Gravity.CENTER_HORIZONTAL);
        islandLp.topMargin = dp(10);
        root.addView(island, islandLp);

        LinearLayout main = new LinearLayout(this);
        main.setOrientation(LinearLayout.VERTICAL);
        main.setPadding(dp(18), dp(48), dp(18), dp(12));
        root.addView(main, new FrameLayout.LayoutParams(-1, -1));

        clockView = new TextView(this);
        clockView.setTextColor(Color.WHITE);
        clockView.setTextSize(44);
        clockView.setTypeface(Typeface.create("sans-serif-light", Typeface.NORMAL));
        clockView.setShadowLayer(8, 0, 2, 0x66000000);
        main.addView(clockView);

        dateView = new TextView(this);
        dateView.setTextColor(0xE6FFFFFF);
        dateView.setTextSize(14);
        dateView.setShadowLayer(6, 0, 1, 0x66000000);
        main.addView(dateView);

        TextView search = new TextView(this);
        search.setText("Search apps");
        search.setTextColor(0xCCFFFFFF);
        search.setTextSize(15);
        search.setGravity(Gravity.CENTER_VERTICAL);
        search.setPadding(dp(18), 0, dp(18), 0);
        search.setBackground(rounded(0x33FFFFFF, 99));
        LinearLayout.LayoutParams searchLp = new LinearLayout.LayoutParams(-1, dp(44));
        searchLp.topMargin = dp(12);
        searchLp.bottomMargin = dp(10);
        main.addView(search, searchLp);
        search.setOnClickListener(v -> openDrawer(true));

        pagesHost = new FrameLayout(this);
        main.addView(pagesHost, new LinearLayout.LayoutParams(-1, 0, 1f));
        pagesStrip = new LinearLayout(this);
        pagesStrip.setOrientation(LinearLayout.HORIZONTAL);
        pagesHost.addView(pagesStrip, new FrameLayout.LayoutParams(-2, -1));

        dots = new LinearLayout(this);
        dots.setOrientation(LinearLayout.HORIZONTAL);
        dots.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams dotsLp = new LinearLayout.LayoutParams(-1, dp(22));
        main.addView(dots, dotsLp);

        dock = new LinearLayout(this);
        dock.setOrientation(LinearLayout.HORIZONTAL);
        dock.setGravity(Gravity.CENTER);
        dock.setPadding(dp(10), dp(10), dp(10), dp(10));
        dock.setBackground(rounded(0x40FFFFFF, 30));
        main.addView(dock, new LinearLayout.LayoutParams(-1, dp(92)));

        buildDrawer();
        buildEditBar();
        buildLaunchOverlay();
        setContentView(root);
    }

    private void buildDrawer() {
        drawer = new LinearLayout(this);
        drawer.setOrientation(LinearLayout.VERTICAL);
        drawer.setPadding(dp(18), dp(52), dp(18), dp(16));
        drawer.setBackgroundColor(0xE60A0A12);
        drawer.setVisibility(View.GONE);

        View handle = new View(this);
        handle.setBackground(rounded(0x66FFFFFF, 99));
        LinearLayout.LayoutParams handleLp = new LinearLayout.LayoutParams(dp(48), dp(5));
        handleLp.gravity = Gravity.CENTER_HORIZONTAL;
        handleLp.bottomMargin = dp(14);
        drawer.addView(handle, handleLp);
        handle.setOnClickListener(v -> closeDrawer());

        EditText searchBox = new EditText(this);
        searchBox.setHint("Search apps");
        searchBox.setHintTextColor(0x99FFFFFF);
        searchBox.setTextColor(Color.WHITE);
        searchBox.setTextSize(16);
        searchBox.setSingleLine(true);
        searchBox.setPadding(dp(18), 0, dp(18), 0);
        searchBox.setBackground(rounded(0x26FFFFFF, 99));
        drawer.addView(searchBox, new LinearLayout.LayoutParams(-1, dp(50)));
        searchBox.addTextChangedListener(new TextWatcher() {
            public void beforeTextChanged(CharSequence s, int a, int b, int c) {}
            public void onTextChanged(CharSequence s, int a, int b, int c) {
                if (drawerAdapter != null) drawerAdapter.filter(s.toString());
            }
            public void afterTextChanged(Editable s) {}
        });
        drawer.setTag(searchBox);

        drawerGrid = new GridView(this);
        drawerGrid.setNumColumns(COLS);
        drawerGrid.setHorizontalSpacing(dp(8));
        drawerGrid.setVerticalSpacing(dp(18));
        drawerGrid.setPadding(0, dp(18), 0, dp(12));
        drawerGrid.setClipToPadding(false);
        drawerAdapter = new DrawerAdapter();
        drawerGrid.setAdapter(drawerAdapter);
        drawerGrid.setOnItemClickListener((parent, view, position, id) -> {
            AppInfo app = drawerAdapter.getItem(position);
            if (app != null) launchApp(app, view);
        });
        drawerGrid.setOnItemLongClickListener((parent, view, position, id) -> {
            setEditMode(true);
            return true;
        });
        drawer.addView(drawerGrid, new LinearLayout.LayoutParams(-1, 0, 1f));
        root.addView(drawer, new FrameLayout.LayoutParams(-1, -1));
    }

    private void buildEditBar() {
        editBar = new LinearLayout(this);
        editBar.setOrientation(LinearLayout.VERTICAL);
        editBar.setGravity(Gravity.CENTER);
        editBar.setPadding(dp(16), dp(12), dp(16), dp(16));
        editBar.setBackground(rounded(0xCC11111A, 28));
        editBar.setVisibility(View.GONE);

        TextView title = new TextView(this);
        title.setText("Depth-Effect Homescreen");
        title.setTextColor(Color.WHITE);
        title.setTextSize(15);
        title.setGravity(Gravity.CENTER);
        title.setBackground(rounded(0x33FFFFFF, 99));
        title.setPadding(dp(18), dp(8), dp(18), dp(8));
        editBar.addView(title);

        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(-1, -2);
        rowLp.topMargin = dp(12);
        editBar.addView(row, rowLp);
        row.addView(editButton("Wallpapers", v -> openWallpaperPicker()));
        row.addView(editButton("Widgets", v -> Toast.makeText(this, "Widgets coming soon", Toast.LENGTH_SHORT).show()));
        row.addView(editButton("Icon Style", v -> cycleIconStyle()));
        row.addView(editButton("Settings", v -> {
            try { startActivity(new Intent(Settings.ACTION_SETTINGS)); }
            catch (Exception e) { Toast.makeText(this, "Settings not available", Toast.LENGTH_SHORT).show(); }
        }));

        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM);
        lp.leftMargin = dp(14); lp.rightMargin = dp(14); lp.bottomMargin = dp(112);
        root.addView(editBar, lp);
    }

    private View editButton(String label, View.OnClickListener listener) {
        TextView b = new TextView(this);
        b.setText(label);
        b.setTextColor(Color.WHITE);
        b.setTextSize(12);
        b.setGravity(Gravity.CENTER);
        b.setBackground(rounded(0x33FFFFFF, 99));
        b.setPadding(dp(10), dp(12), dp(10), dp(12));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, -2, 1f);
        lp.leftMargin = dp(4); lp.rightMargin = dp(4);
        b.setLayoutParams(lp);
        b.setOnClickListener(listener);
        return b;
    }

    private void buildLaunchOverlay() {
        launchOverlay = new FrameLayout(this);
        launchOverlay.setBackgroundColor(Color.BLACK);
        launchOverlay.setAlpha(0f);
        launchOverlay.setVisibility(View.GONE);
        launchIcon = new ImageView(this);
        launchIcon.setScaleType(ImageView.ScaleType.FIT_CENTER);
        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(dp(150), dp(150), Gravity.CENTER);
        launchOverlay.addView(launchIcon, lp);
        root.addView(launchOverlay, new FrameLayout.LayoutParams(-1, -1));
    }

    // ---------- Apps ----------

    private void loadApps() {
        apps.clear();
        iconCache.clear();
        PackageManager pm = getPackageManager();
        Intent intent = new Intent(Intent.ACTION_MAIN);
        intent.addCategory(Intent.CATEGORY_LAUNCHER);
        List<ResolveInfo> resolved = pm.queryIntentActivities(intent, 0);
        Set<String> seen = new HashSet<>();
        for (ResolveInfo ri : resolved) {
            if (ri.activityInfo == null) continue;
            String pkg = ri.activityInfo.packageName;
            String cls = ri.activityInfo.name;
            if (pkg.equals(getPackageName())) continue;
            if (!seen.add(pkg + "/" + cls)) continue;
            CharSequence label = ri.loadLabel(pm);
            apps.add(new AppInfo(label == null ? pkg : label.toString(), pkg, cls));
        }
        Collections.sort(apps, Comparator.comparing(a -> a.label.toLowerCase(Locale.ROOT)));
        applySavedHomeOrder();
        resolveDockApps();
        if (drawerAdapter != null) drawerAdapter.refresh();
    }

    private void applySavedHomeOrder() {
        String saved = getSharedPreferences("launcher", MODE_PRIVATE).getString("homeOrder", "");
        if (saved == null || saved.isEmpty()) return;
        Map<String, Integer> order = new HashMap<>();
        String[] parts = saved.split(",");
        for (int i = 0; i < parts.length; i++) order.put(parts[i], i);
        Collections.sort(apps, (a, b) -> {
            int oa = order.containsKey(a.pkg) ? order.get(a.pkg) : Integer.MAX_VALUE;
            int ob = order.containsKey(b.pkg) ? order.get(b.pkg) : Integer.MAX_VALUE;
            if (oa != ob) return Integer.compare(oa, ob);
            return a.label.compareToIgnoreCase(b.label);
        });
    }

    private void saveHomeOrder() {
        StringBuilder sb = new StringBuilder();
        for (AppInfo a : apps) {
            if (sb.length() > 0) sb.append(',');
            sb.append(a.pkg);
        }
        getSharedPreferences("launcher", MODE_PRIVATE).edit()
                .putString("homeOrder", sb.toString()).apply();
    }

    private AppInfo findByPackage(String pkg) {
        for (AppInfo a : apps) if (a.pkg.equals(pkg)) return a;
        return null;
    }

    private AppInfo resolveIntentApp(Intent intent) {
        try {
            ResolveInfo ri = getPackageManager().resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY);
            if (ri == null || ri.activityInfo == null) return null;
            AppInfo found = findByPackage(ri.activityInfo.packageName);
            if (found != null) return found;
            CharSequence label = ri.loadLabel(getPackageManager());
            return new AppInfo(label == null ? ri.activityInfo.packageName : label.toString(),
                    ri.activityInfo.packageName, ri.activityInfo.name);
        } catch (Exception e) {
            return null;
        }
    }

    private void resolveDockApps() {
        dockApps.clear();
        List<Intent> intents = new ArrayList<>();
        intents.add(new Intent(Intent.ACTION_DIAL));
        intents.add(new Intent(Intent.ACTION_VIEW, Uri.parse("sms:")));
        intents.add(new Intent(MediaStore.ACTION_IMAGE_CAPTURE));
        intents.add(new Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com")));
        Set<String> used = new HashSet<>();
        for (Intent intent : intents) {
            AppInfo app = resolveIntentApp(intent);
            if (app != null && used.add(app.pkg)) dockApps.add(app);
        }
        for (AppInfo app : apps) {
            if (dockApps.size() >= 4) break;
            if (used.add(app.pkg)) dockApps.add(app);
        }
        StringBuilder sb = new StringBuilder();
        for (AppInfo a : dockApps) {
            if (sb.length() > 0) sb.append(',');
            sb.append(a.pkg);
        }
        getSharedPreferences("launcher", MODE_PRIVATE).edit()
                .putString("dockOrder", sb.toString()).apply();
    }

    private Drawable iconFor(AppInfo app) {
        Drawable cached = iconCache.get(app.key());
        if (cached != null && cached.getConstantState() != null) {
            return cached.getConstantState().newDrawable();
        }
        Drawable icon = null;
        try {
            icon = getPackageManager().getActivityIcon(new ComponentName(app.pkg, app.cls));
        } catch (Exception ignored) {}
        if (icon == null) {
            try { icon = getPackageManager().getApplicationIcon(app.pkg); }
            catch (Exception ignored) {}
        }
        if (icon == null) icon = getDrawable(android.R.drawable.sym_def_app_icon);
        if (icon != null) iconCache.put(app.key(), icon);
        return icon != null && icon.getConstantState() != null
                ? icon.getConstantState().newDrawable() : icon;
    }

    // ---------- Home / dock ----------

    private void buildHome() {
        pagesStrip.removeAllViews();
        pageCount = Math.max(1, (apps.size() + PER_PAGE - 1) / PER_PAGE);
        if (currentPage >= pageCount) currentPage = pageCount - 1;
        int pageWidth = getResources().getDisplayMetrics().widthPixels - dp(36);
        for (int page = 0; page < pageCount; page++) {
            GridLayout grid = new GridLayout(this);
            grid.setColumnCount(COLS);
            grid.setRowCount(ROWS);
            grid.setPadding(dp(2), dp(6), dp(2), dp(6));
            for (int i = 0; i < PER_PAGE; i++) {
                int index = page * PER_PAGE + i;
                FrameLayout cell = new FrameLayout(this);
                GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
                lp.width = pageWidth / COLS;
                lp.height = 0;
                lp.rowSpec = GridLayout.spec(i / COLS, 1f);
                lp.columnSpec = GridLayout.spec(i % COLS, 1f);
                cell.setLayoutParams(lp);
                if (index < apps.size()) {
                    cell.addView(makeIconView(apps.get(index), false),
                            new FrameLayout.LayoutParams(dp(iconSizeDp), dp(iconSizeDp), Gravity.CENTER));
                }
                grid.addView(cell);
            }
            pagesStrip.addView(grid, new LinearLayout.LayoutParams(pageWidth, -1));
        }
        buildDots();
        pagesStrip.post(() -> goToPage(currentPage, false));
        saveHomeOrder();
    }

    private void buildDock() {
        dock.removeAllViews();
        for (AppInfo app : dockApps) {
            FrameLayout cell = new FrameLayout(this);
            cell.addView(makeIconView(app, false),
                    new FrameLayout.LayoutParams(dp(Math.min(iconSizeDp, 62)), dp(Math.min(iconSizeDp, 62)), Gravity.CENTER));
            dock.addView(cell, new LinearLayout.LayoutParams(0, -1, 1f));
        }
    }

    private ImageView makeIconView(AppInfo app, boolean drawerIcon) {
        ImageView iv = new ImageView(this);
        iv.setImageDrawable(iconFor(app));
        iv.setScaleType(ImageView.ScaleType.FIT_CENTER);
        applyRoundedClip(iv);
        iv.setContentDescription(app.label);
        iv.setOnClickListener(v -> {
            if (System.currentTimeMillis() < suppressClickUntil) return;
            if (editMode) { setEditMode(false); return; }
            launchApp(app, v);
        });
        iv.setOnLongClickListener(v -> {
            setEditMode(true);
            return true;
        });
        return iv;
    }

    private void applyRoundedClip(View view) {
        final int radius = dp(iconRadiusDp);
        view.setOutlineProvider(new ViewOutlineProvider() {
            @Override public void getOutline(View v, Outline outline) {
                outline.setRoundRect(0, 0, v.getWidth(), v.getHeight(), radius);
            }
        });
        view.setClipToOutline(true);
    }

    private void buildDots() {
        dots.removeAllViews();
        for (int i = 0; i < pageCount; i++) {
            View dot = new View(this);
            dot.setBackground(rounded(i == currentPage ? Color.WHITE : 0x66FFFFFF, 99));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    i == currentPage ? dp(18) : dp(7), dp(7));
            lp.leftMargin = dp(3); lp.rightMargin = dp(3);
            dots.addView(dot, lp);
        }
    }

    private void goToPage(int page, boolean animate) {
        currentPage = Math.max(0, Math.min(page, pageCount - 1));
        int pageWidth = pagesHost.getWidth() > 0
                ? pagesHost.getWidth()
                : getResources().getDisplayMetrics().widthPixels - dp(36);
        float target = -currentPage * (float) pageWidth;
        if (animate) {
            ValueAnimator anim = ValueAnimator.ofFloat(pagesStrip.getTranslationX(), target);
            anim.setDuration(340);
            anim.setInterpolator(new DecelerateInterpolator());
            anim.addUpdateListener(a -> {
                pagesStrip.setTranslationX((float) a.getAnimatedValue());
                updateWallpaperOffset();
            });
            anim.start();
        } else {
            pagesStrip.setTranslationX(target);
            updateWallpaperOffset();
        }
        buildDots();
    }

    private void updateWallpaperOffset() {
        try {
            int pageWidth = Math.max(1, pagesHost.getWidth());
            float offset = pageCount <= 1 ? 0.5f
                    : Math.max(0f, Math.min(1f, (-pagesStrip.getTranslationX() / pageWidth) / (pageCount - 1)));
            if (root.getWindowToken() != null) {
                WallpaperManager.getInstance(this)
                        .setWallpaperOffsets(root.getWindowToken(), offset, 0f);
            }
        } catch (Exception ignored) {}
    }

    // ---------- Drawer ----------

    private void openDrawer(boolean focusSearch) {
        if (drawerOpen) return;
        drawerOpen = true;
        drawer.setVisibility(View.VISIBLE);
        drawer.setTranslationY(drawer.getHeight() > 0 ? drawer.getHeight()
                : getResources().getDisplayMetrics().heightPixels);
        drawer.animate().translationY(0f).setDuration(360)
                .setInterpolator(new DecelerateInterpolator()).start();
        if (focusSearch && drawer.getTag() instanceof EditText) {
            EditText box = (EditText) drawer.getTag();
            box.postDelayed(() -> {
                box.requestFocus();
                android.view.inputmethod.InputMethodManager imm =
                        (android.view.inputmethod.InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
                if (imm != null) imm.showSoftInput(box, 0);
            }, 380);
        }
    }

    private void closeDrawer() {
        if (!drawerOpen) return;
        drawerOpen = false;
        float h = drawer.getHeight() > 0 ? drawer.getHeight()
                : getResources().getDisplayMetrics().heightPixels;
        drawer.animate().translationY(h).setDuration(300)
                .setInterpolator(new DecelerateInterpolator())
                .withEndAction(() -> drawer.setVisibility(View.GONE)).start();
    }

    private class DrawerAdapter extends BaseAdapter {
        private List<AppInfo> filtered = new ArrayList<>(apps);
        void refresh() { filtered = new ArrayList<>(apps); notifyDataSetChanged(); }
        void filter(String query) {
            String q = query == null ? "" : query.trim().toLowerCase(Locale.ROOT);
            filtered = new ArrayList<>();
            for (AppInfo a : apps) {
                if (q.isEmpty() || a.label.toLowerCase(Locale.ROOT).contains(q)) filtered.add(a);
            }
            notifyDataSetChanged();
        }
        public int getCount() { return filtered.size(); }
        public AppInfo getItem(int position) {
            return position >= 0 && position < filtered.size() ? filtered.get(position) : null;
        }
        public long getItemId(int position) { return position; }
        public View getView(int position, View convertView, ViewGroup parent) {
            LinearLayout cell;
            ImageView icon;
            TextView label;
            if (convertView instanceof LinearLayout) {
                cell = (LinearLayout) convertView;
                icon = (ImageView) cell.getChildAt(0);
                label = (TextView) cell.getChildAt(1);
            } else {
                cell = new LinearLayout(MainActivity.this);
                cell.setOrientation(LinearLayout.VERTICAL);
                cell.setGravity(Gravity.CENTER_HORIZONTAL);
                icon = new ImageView(MainActivity.this);
                icon.setScaleType(ImageView.ScaleType.FIT_CENTER);
                cell.addView(icon, new LinearLayout.LayoutParams(dp(58), dp(58)));
                label = new TextView(MainActivity.this);
                label.setTextColor(Color.WHITE);
                label.setTextSize(12);
                label.setGravity(Gravity.CENTER);
                label.setMaxLines(1);
                label.setEllipsize(android.text.TextUtils.TruncateAt.END);
                LinearLayout.LayoutParams labelLp = new LinearLayout.LayoutParams(-1, -2);
                labelLp.topMargin = dp(6);
                cell.addView(label, labelLp);
            }
            AppInfo app = getItem(position);
            if (app != null) {
                icon.setImageDrawable(iconFor(app));
                applyRoundedClip(icon);
                label.setText(app.label);
            }
            return cell;
        }
    }

    // ---------- Launch animation ----------

    private void launchApp(AppInfo app, View source) {
        if (launching) return;
        launching = true;
        Drawable icon = iconFor(app);
        if (icon != null) {
            Bitmap bmp = Bitmap.createBitmap(dp(150), dp(150), Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(bmp);
            icon.setBounds(0, 0, canvas.getWidth(), canvas.getHeight());
            icon.draw(canvas);
            launchIcon.setImageBitmap(bmp);
        }
        launchOverlay.setVisibility(View.VISIBLE);
        launchOverlay.setAlpha(0f);
        launchIcon.setAlpha(1f);
        launchIcon.setScaleX(0.32f);
        launchIcon.setScaleY(0.32f);
        if (source != null) {
            int[] loc = new int[2];
            int[] rootLoc = new int[2];
            source.getLocationOnScreen(loc);
            root.getLocationOnScreen(rootLoc);
            float cx = loc[0] - rootLoc[0] + source.getWidth() / 2f;
            float cy = loc[1] - rootLoc[1] + source.getHeight() / 2f;
            launchIcon.setTranslationX(cx - root.getWidth() / 2f);
            launchIcon.setTranslationY(cy - root.getHeight() / 2f);
        }
        launchOverlay.animate().alpha(1f).setDuration(300).start();
        launchIcon.animate().translationX(0f).translationY(0f)
                .scaleX(1.55f).scaleY(1.55f)
                .setDuration(340)
                .setInterpolator(new OvershootInterpolator(0.7f))
                .withEndAction(() -> startAppActivity(app, source))
                .start();
    }

    private void startAppActivity(AppInfo app, View source) {
        try {
            Intent intent = new Intent(Intent.ACTION_MAIN);
            intent.addCategory(Intent.CATEGORY_LAUNCHER);
            intent.setComponent(new ComponentName(app.pkg, app.cls));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
            Bundle options = null;
            if (source != null) {
                options = android.app.ActivityOptions
                        .makeScaleUpAnimation(source, 0, 0, source.getWidth(), source.getHeight())
                        .toBundle();
            }
            if (options != null) startActivity(intent, options);
            else startActivity(intent);
            overridePendingTransition(android.R.anim.fade_in, android.R.anim.fade_out);
        } catch (Exception e) {
            launching = false;
            launchOverlay.setVisibility(View.GONE);
            Toast.makeText(this, "Could not open " + app.label, Toast.LENGTH_SHORT).show();
        }
    }

    // ---------- Edit mode ----------

    private void setEditMode(boolean enabled) {
        editMode = enabled;
        editBar.setVisibility(enabled ? View.VISIBLE : View.GONE);
        if (enabled) {
            editBar.setAlpha(0f);
            editBar.setTranslationY(dp(30));
            editBar.animate().alpha(1f).translationY(0f).setDuration(280).start();
        }
        applyJiggle(pagesStrip, enabled);
        applyJiggle(dock, enabled);
    }

    private void applyJiggle(View view, boolean enabled) {
        if (view instanceof ImageView) {
            view.animate().cancel();
            if (enabled) {
                ObjectAnimator anim = ObjectAnimator.ofFloat(view, "rotation", -1.8f, 1.8f);
                anim.setDuration(140);
                anim.setRepeatCount(ObjectAnimator.INFINITE);
                anim.setRepeatMode(ObjectAnimator.REVERSE);
                anim.setStartDelay((long) (Math.random() * 120));
                anim.start();
                view.setTag(anim);
            } else {
                Object tag = view.getTag();
                if (tag instanceof ObjectAnimator) ((ObjectAnimator) tag).cancel();
                view.setRotation(0f);
            }
            return;
        }
        if (view instanceof ViewGroup) {
            ViewGroup group = (ViewGroup) view;
            for (int i = 0; i < group.getChildCount(); i++) {
                applyJiggle(group.getChildAt(i), enabled);
            }
        }
    }

    private void cycleIconStyle() {
        if (iconSizeDp == 62) { iconSizeDp = 68; iconRadiusDp = 20; }
        else if (iconSizeDp == 68) { iconSizeDp = 56; iconRadiusDp = 12; }
        else { iconSizeDp = 62; iconRadiusDp = 16; }
        getSharedPreferences("launcher", MODE_PRIVATE).edit()
                .putInt("iconSize", iconSizeDp)
                .putInt("iconRadius", iconRadiusDp).apply();
        buildHome();
        buildDock();
        if (editMode) {
            applyJiggle(pagesStrip, true);
            applyJiggle(dock, true);
        }
        Toast.makeText(this, "Icon size " + iconSizeDp + "dp", Toast.LENGTH_SHORT).show();
    }

    private void openWallpaperPicker() {
        try {
            startActivity(Intent.createChooser(
                    new Intent(Intent.ACTION_SET_WALLPAPER), "Set wallpaper"));
        } catch (Exception e) {
            Toast.makeText(this, "Wallpaper picker not available", Toast.LENGTH_SHORT).show();
        }
    }

    // ---------- Gestures ----------

    @Override public boolean dispatchTouchEvent(MotionEvent event) {
        if (launching) return true;
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                downX = event.getX();
                downY = event.getY();
                draggingPage = false;
                gestureHandled = false;
                dragStartTranslation = pagesStrip.getTranslationX();
                break;
            case MotionEvent.ACTION_MOVE: {
                float dx = event.getX() - downX;
                float dy = event.getY() - downY;
                if (!drawerOpen && !editMode) {
                    if (!draggingPage && Math.abs(dx) > dp(14) && Math.abs(dx) > Math.abs(dy) * 1.2f) {
                        draggingPage = true;
                        suppressClickUntil = System.currentTimeMillis() + 400;
                    }
                    if (draggingPage) {
                        int pageWidth = Math.max(1, pagesHost.getWidth());
                        float min = -(pageCount - 1) * (float) pageWidth;
                        float next = Math.max(min - dp(40), Math.min(dp(40), dragStartTranslation + dx));
                        pagesStrip.setTranslationX(next);
                        updateWallpaperOffset();
                        return true;
                    }
                    if (!gestureHandled && dy < -dp(90) && Math.abs(dy) > Math.abs(dx) * 1.4f) {
                        gestureHandled = true;
                        suppressClickUntil = System.currentTimeMillis() + 400;
                        openDrawer(false);
                        return true;
                    }
                    if (!gestureHandled && dy > dp(110) && downY < dp(180)
                            && Math.abs(dy) > Math.abs(dx) * 1.4f) {
                        gestureHandled = true;
                        expandNotifications();
                        return true;
                    }
                } else if (drawerOpen && !gestureHandled
                        && dy > dp(120) && downY < dp(160)
                        && Math.abs(dy) > Math.abs(dx) * 1.4f) {
                    gestureHandled = true;
                    closeDrawer();
                    return true;
                }
                break;
            }
            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_CANCEL:
                if (draggingPage) {
                    float dx = event.getX() - downX;
                    int target = currentPage;
                    if (dx < -dp(60) && currentPage < pageCount - 1) target++;
                    else if (dx > dp(60) && currentPage > 0) target--;
                    draggingPage = false;
                    suppressClickUntil = System.currentTimeMillis() + 250;
                    goToPage(target, true);
                    return true;
                }
                if (editMode && event.getActionMasked() == MotionEvent.ACTION_UP) {
                    float dx = Math.abs(event.getX() - downX);
                    float dy = Math.abs(event.getY() - downY);
                    if (dx < dp(10) && dy < dp(10)
                            && event.getY() < root.getHeight() - dp(230)) {
                        // Tap on empty home area exits edit mode; icon taps also exit via listener.
                    }
                }
                break;
        }
        return super.dispatchTouchEvent(event);
    }

    private void expandNotifications() {
        try {
            Object service = getSystemService("statusbar");
            if (service != null) {
                service.getClass().getMethod("expandNotificationsPanel").invoke(service);
            }
        } catch (Exception ignored) {}
    }

    // ---------- Misc ----------

    private void startClock() {
        Runnable tick = new Runnable() {
            @Override public void run() {
                Date now = new Date();
                clockView.setText(new SimpleDateFormat("h:mm", Locale.getDefault()).format(now));
                dateView.setText(new SimpleDateFormat("EEEE, d MMMM", Locale.getDefault()).format(now));
                handler.postDelayed(this, 1000);
            }
        };
        tick.run();
    }

    private void registerPackageReceiver() {
        packageReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                loadApps();
                buildHome();
                buildDock();
            }
        };
        IntentFilter filter = new IntentFilter();
        filter.addAction(Intent.ACTION_PACKAGE_ADDED);
        filter.addAction(Intent.ACTION_PACKAGE_REMOVED);
        filter.addAction(Intent.ACTION_PACKAGE_REPLACED);
        filter.addDataScheme("package");
        registerReceiver(packageReceiver, filter);
    }

    private GradientDrawable rounded(int color, int radiusDp) {
        GradientDrawable drawable = new GradientDrawable();
        drawable.setColor(color);
        drawable.setCornerRadius(dp(radiusDp));
        return drawable;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
