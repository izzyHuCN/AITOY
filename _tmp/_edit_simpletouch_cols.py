# -*- coding: utf-8 -*-
import io
p = r"C:\AITOY\esp-spot\example\simple_touch\main\main.c"
t = io.open(p, "r", encoding="utf-8", newline="").read()
ls = t.split("\r\n")
def setline(n, s):        # n is 1-based
    old = ls[n-1]
    ls[n-1] = s
    return old

# ---- 66-69 候选阈值注释 ----
setline(66, "/* 候选阈值：生产基线 + v1 微调档 + 待测三档 + v2s 的 0.020（6 列，2026-09-29） */")
setline(67, "/*   必须与 sdkconfig.console-test(-v0/-v1/-s2/-s3/-s4) / sdkconfig.console-test-  */")
setline(68, "/*   v2(-v2s) 里的 ESP_SPOT_TOUCH_THRESHOLD_MILLI 一致（60 / 50 / 35 / 15 / 8 /   */")
setline(69, "/*   20），也就是与真源 tools\touch-levels.txt 一致。                          */")
# ---- 120 列宽 ----
setline(120, " * 列宽 8：6 列并排时整行还在一屏内读得下（原来是 4 列 x 10）。 */")
# ---- 137-142 表头档位说明 ----
setline(137, '    ESP_LOGI(TAG, "候选阈值（变化率 = (当前值-静止值)/静止值，达到阈值就算摸到）:");')
setline(138, '    ESP_LOGI(TAG, "  L1=0.060=6.0%%   菜单第 15 项 5 号档（base 基线，隔毛绒偏钝）");')
setline(139, '    ESP_LOGI(TAG, "  L2=0.050=5.0%%   菜单第 15 项 1 号档（v1 微调档，本次主推）");')
setline(140, '    ESP_LOGI(TAG, "  L3=0.035=3.5%%   菜单第 15 项 2 号档（v2，上次调过头的那个）");')
setline(141, '    ESP_LOGI(TAG, "  L4=0.015=1.5%%   旧档3 build-test-sens.bat 3（单变量对照）");')
setline(142, '    ESP_LOGI(TAG, "  L5=0.008=0.8%%   旧档4 build-test-sens.bat 4（只用来看电路极限）");')
ls[142:142] = ['    ESP_LOGI(TAG, "  L6=0.020=2.0%%   菜单第 15 项 3 号档（v2s 更灵）");']
# ---- 列头（插入后行号 +1 已生效，重新定位）----
i = ls.index('    ESP_LOGI(TAG, "  pad         raw    base   delta%% | %-9s %-9s %-9s %-9s %-9s",')
ls[i]   = '    ESP_LOGI(TAG, "  pad         raw    base   delta%% | %-9s %-9s %-9s %-9s %-9s %-9s",'
ls[i+1] = '             kLevelNames[0], kLevelNames[1], kLevelNames[2], kLevelNames[3], kLevelNames[4],'
ls.insert(i+2, '             kLevelNames[5]);')
# ---- 5 个通道 + 5 个候选 ----
i = ls.index('    ESP_LOGI(TAG, " 触摸标定读数：5 个通道 + 5 个候选阈值同时判定");')
ls[i] = '    ESP_LOGI(TAG, " 触摸标定读数：5 个通道 + 6 个候选阈值同时判定");'
# ---- 数据行 ----
i = ls.index('            ESP_LOGI(TAG, "  %s %6" PRIu32 " %6" PRIu32 "  %+6.2f%% | %s %s %s %s %s",')
ls[i]   = '            ESP_LOGI(TAG, "  %s %6" PRIu32 " %6" PRIu32 "  %+6.2f%% | %s %s %s %s %s %s",'
ls[i+1] = '                     kPads[pi].name, raw, s_base[pi], delta_pct,'
ls[i+2] = '                     cells[0], cells[1], cells[2], cells[3], cells[4], cells[5]);'
io.open(p, "w", encoding="utf-8", newline="").write("\r\n".join(ls))
print("[ok] simple_touch main.c -> 6 列")
