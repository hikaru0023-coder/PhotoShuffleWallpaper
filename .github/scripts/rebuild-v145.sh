#!/usr/bin/env bash
set -euo pipefail

mkdir -p app/src/main/java/com/light/photoshufflewallpaper app/src/main/res
cp -R decoded/res/. app/src/main/res/
cp decompiled/sources/com/light/photoshufflewallpaper/PhotoWallpaperService.java app/src/main/java/com/light/photoshufflewallpaper/
cp decompiled/sources/com/light/photoshufflewallpaper/ImageFolder.java app/src/main/java/com/light/photoshufflewallpaper/
cp decoded/AndroidManifest.xml app/src/main/AndroidManifest.xml
python3 - <<'PY'
from pathlib import Path
p = Path("app/src/main/java/com/light/photoshufflewallpaper/PhotoWallpaperService.java")
s = p.read_text()
s = s.replace("import android.view.Choreographer;", "import android.view.Choreographer;\nimport android.view.MotionEvent;")
import re
pattern = r"return ImageDecoder\.decodeBitmap\(source, new ImageDecoder\.OnHeaderDecodedListener\(\)\s*\{.*?\}\s*\}\s*\);"
new_listener = """return ImageDecoder.decodeBitmap(source, (imageDecoder, imageInfo, source2) -> {
    int width = imageInfo.getSize().getWidth();
    int height = imageInfo.getSize().getHeight();
    float scale = Math.min(1.0f, Math.max(targetWidth / (float) width, targetHeight / (float) height));
    imageDecoder.setTargetSize(Math.max(1, Math.round(width * scale)), Math.max(1, Math.round(height * scale)));
    imageDecoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
});"""
s, replacements = re.subn(pattern, new_listener, s, count=1, flags=re.S)
if replacements != 1:
    raise SystemExit("Could not patch ImageDecoder listener")
s = s.replace("private boolean animationActive;", "private boolean animationActive;\n        private float zoomScale = 1.0f;\n        private float panX = 0.0f;\n        private float panY = 0.0f;\n        private float pinchStartDistance = 0.0f;\n        private float pinchStartZoom = 1.0f;\n        private float pinchStartMidX = 0.0f;\n        private float pinchStartMidY = 0.0f;\n        private float pinchStartPanX = 0.0f;\n        private float pinchStartPanY = 0.0f;")
s = re.sub(r"new PhotoWallpaperService\$PhotoEngine\$\$?ExternalSyntheticLambda0\(this\)", "() -> redrawOrStart()", s)
s = re.sub(r"new PhotoWallpaperService\$PhotoEngine\$\$?ExternalSyntheticLambda1\(this\)", "() -> cancelTransition()", s)
s = s.replace("super(PhotoWallpaperService.this);", "super();")
s = s.replace("super();\n            this.random", "super();\n            setTouchEventsEnabled(true);\n            this.random")
s, n1 = re.subn(r"this\.vsyncWatchdog = new Runnable\(\) \{.*?this\.f\$0\.lambda\$new\$0\(\);.*?\n\s*\};", "this.vsyncWatchdog = () -> PhotoEngine.this.lambda$new$0();", s, count=1, flags=re.S)
s, n2 = re.subn(r"this\.animationWatchdog = new Runnable\(\) \{.*?this\.f\$0\.lambda\$new\$1\(\);.*?\n\s*\};", "this.animationWatchdog = () -> PhotoEngine.this.lambda$new$1();", s, count=1, flags=re.S)
s, n3 = re.subn(r"PhotoEngine\.this\.worker\.post\(new Runnable\(\) \{.*?this\.f\$0\.lambda\$onReceive\$0\(\);.*?\n\s*\}\);", "PhotoEngine.this.worker.post(() -> AnonymousClass1.this.lambda$onReceive$0());", s, count=1, flags=re.S)
s, n4 = re.subn(r"this\.worker\.post\(new Runnable\(\) \{.*?this\.f\$0\.lambda\$onCreate\$2\(\);.*?\n\s*\}\);", "this.worker.post(() -> PhotoEngine.this.lambda$onCreate$2());", s, count=1, flags=re.S)
s, n5 = re.subn(r"this\.worker\.post\(new Runnable\(\) \{.*?this\.f\$0\.lambda\$onDestroy\$3\(\);.*?\n\s*\}\);", "this.worker.post(() -> PhotoEngine.this.lambda$onDestroy$3());", s, count=1, flags=re.S)
if (n1,n2,n3,n4,n5) !=(1,1,1,1,1): raise SystemExit("synthetic callback patch mismatch "+str((n1,n2,n3,n4,n5)))

marker = "        @Override // android.service.wallpaper.WallpaperService.Engine\n        public void onVisibilityChanged(boolean isVisible) {"
touch = """        @Override
public void onTouchEvent(MotionEvent event) {
    super.onTouchEvent(event);
    int action = event.getActionMasked();
    if (action == MotionEvent.ACTION_POINTER_DOWN && event.getPointerCount() >= 2) {
        float x1 = event.getX(0), y1 = event.getY(0);
        float x2 = event.getX(1), y2 = event.getY(1);
        pinchStartDistance = (float) Math.hypot(x2 - x1, y2 - y1);
        pinchStartZoom = zoomScale;
        pinchStartMidX = (x1 + x2) * 0.5f;
        pinchStartMidY = (y1 + y2) * 0.5f;
        pinchStartPanX = panX;
        pinchStartPanY = panY;
    } else if (action == MotionEvent.ACTION_MOVE && event.getPointerCount() >= 2 && pinchStartDistance > 0.0f) {
        float x1 = event.getX(0), y1 = event.getY(0);
        float x2 = event.getX(1), y2 = event.getY(1);
        float distance = (float) Math.hypot(x2 - x1, y2 - y1);
        float midX = (x1 + x2) * 0.5f;
        float midY = (y1 + y2) * 0.5f;
        zoomScale = Math.max(1.0f, Math.min(4.0f, pinchStartZoom * distance / pinchStartDistance));
        panX = pinchStartPanX + midX - pinchStartMidX;
        panY = pinchStartPanY + midY - pinchStartMidY;
        if (worker != null) {
            worker.post(() -> {
                if (visible && currentBitmap != null && !currentBitmap.isRecycled()) drawBitmap(currentBitmap);
            });
        }
    } else if (action == MotionEvent.ACTION_POINTER_UP || action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
        pinchStartDistance = 0.0f;
    }
}
  
"""
if marker not in s:
    raise SystemExit("Could not locate onVisibilityChanged insertion point")
s = s.replace(marker, touch + marker, 1)
s = s.replace("float scale = Math.max(canvas.getWidth() / bitmap.getWidth(), canvas.getHeight() / bitmap.getHeight()) * extraScale;", "float scale = Math.max(canvas.getWidth() / bitmap.getWidth(), canvas.getHeight() / bitmap.getHeight()) * extraScale * zoomScale;")
s = s.replace("float dx = ((canvas.getWidth() - (bitmap.getWidth() * scale)) / 2.0f) + offsetX;", "float dx = ((canvas.getWidth() - (bitmap.getWidth() * scale)) / 2.0f) + offsetX + panX;")
s = s.replace("float dy = ((canvas.getHeight() - (bitmap.getHeight() * scale)) / 2.0f) + offsetY;", "float dy = ((canvas.getHeight() - (bitmap.getHeight() * scale)) / 2.0f) + offsetY + panY;")
s = s.replace("this.transitionBitmap = nextBitmap;\n            this.transitionStartUptime", "this.transitionBitmap = nextBitmap;\n            this.zoomScale = 1.0f;\n            this.panX = 0.0f;\n            this.panY = 0.0f;\n            this.transitionStartUptime", 1)
s = s.replace("Bitmap oldBitmap = this.currentBitmap;\n            this.currentBitmap = nextBitmap;\n            if (oldBitmap", "Bitmap oldBitmap = this.currentBitmap;\n            this.currentBitmap = nextBitmap;\n            this.zoomScale = 1.0f;\n            this.panX = 0.0f;\n            this.panY = 0.0f;\n            if (oldBitmap", 1)
s = s.replace("lambda$new$0", "onVsyncWatchdogTimeout")
s = s.replace("lambda$new$1", "onAnimationWatchdogTimeout")
s = s.replace("lambda$onReceive$0", "handleScreenOn")
s = s.replace("lambda$onCreate$2", "initializeChoreographer")
s = s.replace("lambda$onDestroy$3", "cleanupEngine")
p.write_text(s)

p = Path("app/src/main/java/com/light/photoshufflewallpaper/MainActivity.java")
main = """package com.light.photoshufflewallpaper;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ComponentName;
import android.content.Intent;
import android.content.SharedPreferences;
import android.database.Cursor;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.view.View;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.CompoundButton;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.RadioButton;
import android.widget.RadioGroup;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import java.util.ArrayList;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends Activity {
    static final String KEY_FOLDER = "folder_uri";
    static final String KEY_INTERVAL_SECONDS = "interval_seconds";
    static final String KEY_KEEP_SCREEN_ON = "keep_screen_on";
    static final String KEY_TARGET_FPS = "target_fps";
    private static final int PICK_FOLDER = 1001;
    static final String PREFS = "photo_wallpaper";
    private Button applyButton;
    private TextView countText;
    private final ExecutorService executor = Executors.newSingleThreadExecutor();
    private TextView folderText;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().setStatusBarColor(Color.WHITE);
        getWindow().getDecorView().setSystemUiVisibility(8192);
        setContentView(buildUi());
        refreshSelection();
    }

    private View buildUi() {
        int pad = dp(24);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(pad, dp(32), pad, pad);
        TextView title = text("照片輪播桌布", 30, Color.rgb(35,30,40));
        title.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        root.addView(title);
        root.addView(text("從指定資料夾隨機選取照片，自動切換桌布。",17,Color.rgb(73,69,79)), params(-1,-2,0,10,0,24));
        TextView step1 = text("1　選擇照片資料夾",20,Color.rgb(35,30,40));
        step1.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        root.addView(step1, params(-1,-2,0,0,0,12));
        folderText = text("尚未選擇資料夾",15,Color.rgb(73,69,79));
        folderText.setBackgroundColor(Color.rgb(244,239,247));
        folderText.setPadding(dp(16),dp(14),dp(16),dp(14));
        root.addView(folderText,params(-1,-2,0,0,0,8));
        countText = text("",15,Color.rgb(73,69,79));
        root.addView(countText,params(-1,-2,0,0,0,12));
        Button choose = button("選擇資料夾");
        choose.setOnClickListener(v -> chooseFolder());
        root.addView(choose,params(-1,dp(52),0,0,0,8));
        Button manage = button("管理照片（長按照片可刪除）");
        manage.setOnClickListener(v -> showPhotoManager());
        root.addView(manage,params(-1,dp(52),0,0,0,28));

        TextView step2 = text("2　設定輪播方式",20,Color.rgb(35,30,40));
        step2.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        root.addView(step2,params(-1,-2,0,0,0,12));
        SharedPreferences prefs = getSharedPreferences(PREFS,0);
        int savedInterval = prefs.getInt(KEY_INTERVAL_SECONDS,10);
        RadioGroup intervals = new RadioGroup(this);
        intervals.setOrientation(RadioGroup.HORIZONTAL);
        RadioButton six = radio("6 秒"), eight = radio("8 秒"), ten = radio("10 秒");
        intervals.addView(six,new RadioGroup.LayoutParams(0,dp(48),1));
        intervals.addView(eight,new RadioGroup.LayoutParams(0,dp(48),1));
        intervals.addView(ten,new RadioGroup.LayoutParams(0,dp(48),1));
        intervals.check(savedInterval==6?six.getId():savedInterval==8?eight.getId():ten.getId());
        intervals.setOnCheckedChangeListener((g,id)->getSharedPreferences(PREFS,0).edit().putInt(KEY_INTERVAL_SECONDS,id==six.getId()?6:id==eight.getId()?8:10).apply());
        root.addView(intervals,params(-1,dp(52),0,0,0,8));

        TextView fpsLabel = text("淡出淡入過場幀率",16,Color.rgb(35,30,40));
        fpsLabel.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        root.addView(fpsLabel,params(-1,-2,0,4,0,4));
        RadioGroup fpsGroup = new RadioGroup(this);
        fpsGroup.setOrientation(RadioGroup.HORIZONTAL);
        RadioButton ninety = radio("90 fps"), oneTwenty = radio("120 fps");
        fpsGroup.addView(ninety,new RadioGroup.LayoutParams(0,dp(48),1));
        fpsGroup.addView(oneTwenty,new RadioGroup.LayoutParams(0,dp(48),1));
        fpsGroup.check(prefs.getInt(KEY_TARGET_FPS,90)==120?oneTwenty.getId():ninety.getId());
        fpsGroup.setOnCheckedChangeListener((g,id)->getSharedPreferences(PREFS,0).edit().putInt(KEY_TARGET_FPS,id==oneTwenty.getId()?120:90).apply());
        root.addView(fpsGroup,params(-1,dp(52),0,0,0,8));

        CheckBox keep = new CheckBox(this);
        keep.setText("輪播時保持螢幕亮著（較耗電）");
        keep.setTextSize(16);
        keep.setTextColor(Color.rgb(35,30,40));
        keep.setChecked(prefs.getBoolean(KEY_KEEP_SCREEN_ON,true));
        keep.setOnCheckedChangeListener((b,checked)->getSharedPreferences(PREFS,0).edit().putBoolean(KEY_KEEP_SCREEN_ON,checked).apply());
        root.addView(keep,params(-1,dp(52),0,0,0,24));
        TextView step3 = text("3　套用為動態桌布",20,Color.rgb(35,30,40));
        step3.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        root.addView(step3,params(-1,-2,0,0,0,12));
        applyButton = button("預覽並套用桌布");
        applyButton.setOnClickListener(v->openWallpaperPreview());
        root.addView(applyButton,params(-1,dp(52),0,0,0,18));
        TextView note = text("使用說明\\n• 可選擇每 6、8 或 10 秒切換照片\\n• 支援所選資料夾及子資料夾內的圖片\\n• 可選擇 90fps 或 120fps；實際幀率依手機螢幕與系統限制\\n• 可在桌布支援觸控的情況下雙指縮放及移動照片\\n• 在照片管理中長按照片可刪除，刪除前會再次確認\\n• 保持亮屏只在桌布可見時生效；離開桌面後自動釋放",14,Color.rgb(73,69,79));
        note.setLineSpacing(0,1.25f);
        root.addView(note);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(root);
        return scroll;
    }

    private RadioButton radio(String value) {
        RadioButton b = new RadioButton(this);
        b.setId(View.generateViewId());
        b.setText(value);
        b.setTextSize(16);
        return b;
    }
    private TextView text(String value,float size,int color) { TextView t=new TextView(this); t.setText(value); t.setTextSize(size); t.setTextColor(color); return t; }
    private Button button(String value) { Button b=new Button(this); b.setText(value); b.setTextSize(16); b.setTextColor(Color.WHITE); b.setAllCaps(false); b.setGravity(17); b.setBackgroundColor(Color.rgb(103,80,164)); return b; }
    private LinearLayout.LayoutParams params(int w,int h,int l,int t,int r,int b) { LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(w,h); p.setMargins(dp(l),dp(t),dp(r),dp(b)); return p; }
    private int dp(int v) { return Math.round(v*getResources().getDisplayMetrics().density); }

    private void chooseFolder() {
        Intent i=new Intent("android.intent.action.OPEN_DOCUMENT_TREE");
        i.addFlags(195);
        startActivityForResult(i,PICK_FOLDER);
    }

    private void showPhotoManager() {
        String value=getSharedPreferences(PREFS,0).getString(KEY_FOLDER,null);
        if(value==null) { Toast.makeText(this,"請先選擇照片資料夾",Toast.LENGTH_SHORT).show(); return; }
        ArrayList<Uri> photos=new ArrayList<>(ImageFolder.listImages(getContentResolver(),Uri.parse(value)));
        if(photos.isEmpty()) { Toast.makeText(this,"資料夾內沒有可管理的照片",Toast.LENGTH_SHORT).show(); return; }
        ArrayList<String> labels=new ArrayList<>();
        for(Uri uri:photos) labels.add(displayName(uri));
        ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_list_item_1,labels);
        ListView list=new ListView(this);
        list.setAdapter(adapter);
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle("照片管理（長按照片刪除）").setView(list).setNegativeButton("關閉",null).create();
        list.setOnItemLongClickListener((parent,view,position,id)->{
            Uri target=photos.get(position);
            String name=labels.get(position);
            new AlertDialog.Builder(this).setTitle("確認刪除照片")
                .setMessage("確定要刪除「"+name+"」嗎？此操作無法復原。")
                .setNegativeButton("取消",null)
                .setPositiveButton("確認刪除",(d,which)->{
                    try {
                        if(DocumentsContract.deleteDocument(getContentResolver(),target)) {
                            photos.remove(position); labels.remove(position); adapter.notifyDataSetChanged();
                            countText.setText("找到 "+photos.size()+" 張圖片");
                            Toast.makeText(this,"照片已刪除",Toast.LENGTH_SHORT).show();
                            if(photos.isEmpty()) dialog.dismiss();
                        } else Toast.makeText(this,"刪除失敗，請確認資料夾權限",Toast.LENGTH_LONG).show();
                    } catch(Exception e) { Toast.makeText(this,"刪除失敗："+e.getMessage(),Toast.LENGTH_LONG).show(); }
                }).show();
            return true;
        });
        dialog.show();
    }

    private String displayName(Uri uri) {
        Cursor c=null;
        try {
            c=getContentResolver().query(uri,new String[]{DocumentsContract.Document.COLUMN_DISPLAY_NAME},null,null,null);
            if(c!=null && c.moveToFirst()) return c.getString(0);
        } catch(Exception ignored) { }
        finally { if(c!=null)c.close(); }
        return uri.getLastPathSegment()==null?"未命名照片":uri.getLastPathSegment();
    }

    @Override protected void onActivityResult(int requestCode,int resultCode,Intent data) {
        super.onActivityResult(requestCode,resultCode,data);
        if(requestCode!=PICK_FOLDER || resultCode!=RESULT_OK || data==null || data.getData()==null) return;
        Uri uri=data.getData();
        try {
            getContentResolver().takePersistableUriPermission(uri,data.getFlags() & (Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION));
            getSharedPreferences(PREFS,0).edit().putString(KEY_FOLDER,uri.toString()).apply();
            refreshSelection();
        } catch(SecurityException e) { Toast.makeText(this,"無法保留資料夾權限，請重新選擇",Toast.LENGTH_LONG).show(); }
    }

    private void refreshSelection() {
        String value=getSharedPreferences(PREFS,0).getString(KEY_FOLDER,null);
        if(value==null) { folderText.setText("尚未選擇資料夾"); countText.setText(""); applyButton.setEnabled(false); return; }
        Uri uri=Uri.parse(value);
        folderText.setText(readableFolderName(uri));
        countText.setText("正在計算圖片數量…");
        applyButton.setEnabled(false);
        executor.execute(()->{
            int count=ImageFolder.listImages(getContentResolver(),uri).size();
            runOnUiThread(()->{ countText.setText(count>0?"找到 "+count+" 張圖片":"此資料夾找不到可用圖片"); applyButton.setEnabled(count>0); });
        });
    }

    private String readableFolderName(Uri uri) {
        try { String id=DocumentsContract.getTreeDocumentId(uri); int split=id.lastIndexOf(':'); String name=split>=0?id.substring(split+1):id; return name.isEmpty()?"已選擇儲存空間根目錄":name; }
        catch(Exception e) { return uri.toString(); }
    }

    private void openWallpaperPreview() {
        ComponentName component=new ComponentName(this,PhotoWallpaperService.class);
        Intent i=new Intent("android.service.wallpaper.CHANGE_LIVE_WALLPAPER");
        i.putExtra("android.service.wallpaper.extra.LIVE_WALLPAPER_COMPONENT",component);
        try { startActivity(i); }
        catch(Exception e) { try { startActivity(new Intent("android.service.wallpaper.LIVE_WALLPAPER_CHOOSER")); } catch(Exception e2) { Toast.makeText(this,"此手機無法開啟動態桌布設定",Toast.LENGTH_SHORT).show(); } }
    }

    @Override protected void onDestroy() { executor.shutdownNow(); super.onDestroy(); }
}
"""
p.write_text(main)

manifest = Path("app/src/main/AndroidManifest.xml")
m = manifest.read_text()
m = m.replace('android:versionCode="12"', 'android:versionCode="13"').replace('android:versionName="1.4.4"', 'android:versionName="1.4.5"')
manifest.write_text(m)
PY

cat > settings.gradle <<'EOF'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS); repositories { google(); mavenCentral() } }
rootProject.name = 'PhotoShuffleWallpaper'
include ':app'
EOF
cat > build.gradle <<'EOF'
plugins {
    id 'com.android.application' version '8.7.3' apply false
}
EOF
cat > app/build.gradle <<'EOF'
plugins { id 'com.android.application' }
android {
    namespace 'com.light.photoshufflewallpaper'
    compileSdk 35
    defaultConfig {
        applicationId 'com.light.photoshufflewallpaper'
        minSdk 26
        targetSdk 35
        versionCode 13
        versionName '1.4.5'
    }
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
}
EOF
