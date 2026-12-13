ui_print "- Watch NetFix 看门狗"
ui_print "- 开机后监测注网状态 60 轮(约2小时)"
ui_print "- 未注册/驻留错误网络时自动强制重搜"
ui_print "- 阶梯升级: 飞行模式重搜 -> RIL 重启 -> 整机重启"
ui_print "- 日志: /data/local/tmp/netfix.log"
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
