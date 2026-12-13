package com.watch.netmon2;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.Handler;
import android.telephony.ServiceState;
import android.telephony.SignalStrength;
import android.telephony.TelephonyManager;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import java.io.BufferedReader;
import java.io.DataOutputStream;
import java.io.InputStreamReader;
import java.lang.reflect.Method;
import java.util.List;

public class MainActivity extends Activity {
    private TelephonyManager tm;
    private TextView tvStatus, tvOp, tvTech, tvEmg, tvSim, tvDetail, tvLog;
    private LinearLayout opList;
    private Handler h = new Handler();

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        tm = (TelephonyManager) getSystemService(Context.TELEPHONY_SERVICE);
        ScrollView sc = new ScrollView(this);
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setPadding(24, 24, 24, 24);
        tvStatus = mkTitle(l);
        tvOp = mkRow(l, "运营商");
        tvTech = mkRow(l, "制式");
        tvEmg = mkRow(l, "紧急驻留");
        tvSim = mkRow(l, "SIM");
        tvDetail = mkRow(l, "信号");
        opList = new LinearLayout(this);
        opList.setOrientation(LinearLayout.VERTICAL);
        l.addView(opList);
        mkBtn(l, "立即刷新", new Runnable() { public void run() { update(); } });
        mkBtn(l, "重新搜网(飞行模式)", new Runnable() { public void run() {
            log("触发重搜中...");
            su("settings put global airplane_mode_on 1; am broadcast -a android.intent.action.AIRPLANE_MODE_CHANGED --ez state true; sleep 20; settings put global airplane_mode_on 0; am broadcast -a android.intent.action.AIRPLANE_MODE_CHANGED --ez state false");
            log("已触发重搜");
        }});
        mkBtn(l, "重启RIL", new Runnable() { public void run() {
            su("setprop ctl.restart vendor.ril-daemon");
            log("已重启 RIL");
        }});
        mkBtn(l, "重载modem(强效)", new Runnable() { public void run() {
            log("重载 modem 三件套...");
            su("setprop persist.vendor.sys.modemreset 1; setprop ctl.restart vendor.modem_control; sleep 3; setprop ctl.restart vendor.modemd; sleep 3; setprop ctl.restart vendor.ril-daemon");
            log("modem 已重载, 30秒后自动刷新");
            h.postDelayed(new Runnable() { public void run() { update(); }}, 30000);
        }});
        TextView t2 = new TextView(this);
        t2.setText("可用运营商(点击手动注册):");
        t2.setPadding(0, 30, 0, 10);
        t2.setTextColor(Color.WHITE);
        l.addView(t2);
        mkBtn(l, "注册: 中国电信(46011)", new Runnable() { public void run() { regManual("46011", "中国电信"); } });
        mkBtn(l, "注册: 中国移动(46000)", new Runnable() { public void run() { regManual("46000", "中国移动"); } });
        mkBtn(l, "注册: 中国联通(46001)", new Runnable() { public void run() { regManual("46001", "中国联通"); } });
        mkBtn(l, "恢复自动注册", new Runnable() { public void run() { regAuto(); } });
        opList = new LinearLayout(this);
        opList.setOrientation(LinearLayout.VERTICAL);
        l.addView(opList);
        tvLog = new TextView(this);
        tvLog.setTextColor(Color.parseColor("#8fff8f"));
        tvLog.setPadding(0, 30, 0, 0);
        l.addView(tvLog);
        sc.addView(l);
        setContentView(sc);
        try {
            if (checkSelfPermission("android.permission.READ_PHONE_STATE") != 0) {
                requestPermissions(new String[]{"android.permission.READ_PHONE_STATE"}, 1);
            }
        } catch (Throwable t) { }
        update();
        h.postDelayed(new Runnable() { public void run() { update(); }}, 2000);
        h.postDelayed(new Runnable() { public void run() {
            update();
            h.postDelayed(this, 3000);
        }}, 3000);
    }

    private TextView mkTitle(LinearLayout l) {
        TextView t = new TextView(this);
        t.setTextSize(22);
        t.setTypeface(null, Typeface.BOLD);
        t.setTextColor(Color.WHITE);
        l.addView(t);
        return t;
    }

    private TextView mkRow(LinearLayout l, String name) {
        TextView t = new TextView(this);
        t.setTextSize(16);
        t.setTextColor(Color.WHITE);
        t.setText(name + ": ...");
        t.setPadding(0, 8, 0, 8);
        l.addView(t);
        return t;
    }

    private void mkBtn(LinearLayout l, String name, final Runnable r) {
        Button b = new Button(this);
        b.setText(name);
        b.setAllCaps(false);
        b.setOnClickListener(new View.OnClickListener() { public void onClick(View v) {
            new Thread(r).start();
        }});
        l.addView(b, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
    }

    private String su(String cmd) {
        try {
            Process p = Runtime.getRuntime().exec("su");
            DataOutputStream os = new DataOutputStream(p.getOutputStream());
            os.writeBytes(cmd + "\nexit\n");
            os.flush();
            BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()));
            StringBuilder sb = new StringBuilder();
            String line;
            while ((line = r.readLine()) != null) sb.append(line).append("\n");
            p.waitFor();
            return sb.toString().trim();
        } catch (Throwable t) { return "ERR:" + t; }
    }

    private void log(final String s) {
        h.post(new Runnable() { public void run() { tvLog.setText(s); } });
    }

    private String regText(ServiceState ss) {
        if (ss == null) return "?";
        int r = ss.getState();
        if (r == ServiceState.STATE_IN_SERVICE) return "在网(HOME)";
        if (r == ServiceState.STATE_EMERGENCY_ONLY) return "仅紧急(错误网络)";
        if (r == ServiceState.STATE_POWER_OFF) return "射频关闭";
        if (r == ServiceState.STATE_OUT_OF_SERVICE)
            return "服务外" + (emgOf(ss) ? "(紧急驻留-错误网络)" : "");
        return "未知(" + r + ")";
    }

    private boolean emgOf(ServiceState ss) {
        try { return (Boolean) ss.getClass().getMethod("isEmergencyOnly").invoke(ss); }
        catch (Throwable t) { return ss != null && ss.getState() == ServiceState.STATE_EMERGENCY_ONLY; }
    }
    private boolean good(ServiceState ss) {
        return ss != null && ss.getState() == ServiceState.STATE_IN_SERVICE;
    }

    private String battery() {
        try {
            Intent i = registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            return i.getIntExtra("level", -1) + "%";
        } catch (Throwable t) { return "?"; }
    }

    private void update() {
        try {
            ServiceState ss = tm.getServiceState();
            String op = tm.getNetworkOperatorName() == null ? "" : tm.getNetworkOperatorName();
            String num = tm.getNetworkOperator() == null ? "" : tm.getNetworkOperator();
            boolean emg = ss != null && emgOf(ss);
            String tech = "无";
            int nt = tm.getNetworkType();
            if (nt >= 3 && nt < 9) tech = "3G";
            else if (nt == 13) tech = "2G";
            else if (nt >= 9) tech = "LTE";
            boolean ok = good(ss) && !emg;
            tvStatus.setText("网络状态: " + regText(ss) + (ok ? " OK" : " !!"));
            tvStatus.setTextColor(ok ? Color.parseColor("#7fff7f") : Color.parseColor("#ff7f7f"));
            tvOp.setText("运营商: " + (op.isEmpty() ? "未注册" : op + " (" + num + ")") + (emg ? " [紧急驻留]" : ""));
            tvTech.setText("制式: " + tech);
            tvSim.setText("SIM: " + tm.getSimState() + " " + tm.getSimOperatorName());
            String sig = "";
            try {
                SignalStrength s = tm.getSignalStrength();
                if (s != null) sig = "level " + s.getLevel();
            } catch (Throwable t) { }
            tvDetail.setText("信号: " + sig + "  电量: " + battery());
        } catch (Throwable t) {
            tvStatus.setText("错误: " + t);
        }
    }

    private void regManual(final String numeric, final String name) {
        try {
            log("注册到 " + name + " (" + numeric + ")...");
            new Thread(new Runnable() { public void run() {
                try {
                    Method m = tm.getClass().getMethod("setNetworkSelectionModeManual", String.class, boolean.class);
                    m.invoke(tm, numeric, true);
                    h.post(new Runnable() { public void run() {
                        log("已提交: " + name);
                        h.postDelayed(new Runnable() { public void run() { update(); }}, 8000);
                    }});
                } catch (Throwable t) {
                    h.post(new Runnable() { public void run() { log("失败: " + t.getMessage()); }});
                }
            }}).start();
        } catch (Throwable t) { log("ERR " + t); }
    }

    private void regAuto() {
        try {
            Method m = tm.getClass().getMethod("setNetworkSelectionModeAutomatic");
            m.invoke(tm);
            log("已切回自动注册");
            h.postDelayed(new Runnable() { public void run() { update(); }}, 8000);
        } catch (Throwable t) { log("ERR " + t); }
    }

    private String callS(Object o, String m) {
        try { return (String) o.getClass().getMethod(m).invoke(o); }
        catch (Throwable t) { return "?"; }
    }

    private void selOp(final String numeric) {
        try {
            Method m = tm.getClass().getMethod("setNetworkSelectionModeManual", String.class, boolean.class);
            m.invoke(tm, numeric, true);
            log("已请求注册: " + numeric);
            h.postDelayed(new Runnable() { public void run() { update(); }}, 5000);
        } catch (Throwable t) {
            log("手动选网失败: " + t.getMessage());
            Toast.makeText(this, "手动选网失败: " + t.getMessage(), Toast.LENGTH_LONG).show();
        }
    }
}
