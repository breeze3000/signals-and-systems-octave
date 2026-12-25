% exp03_flicker_fft.m
% 第 3 章实验：频域分析与工频闪烁抑制
% 运行：octave exp03_flicker_fft.m
% 依赖：无
%
% 核心知识点：
%   1) 30fps 相机采样 100Hz 亮度调制 -> 混叠到 10Hz（拍频）
%   2) 曝光积分等效于 sinc 低通，曝光时间为工频周期整数倍时可完全抑制

more off;

% ---- 绘图后端：qt 支持离屏 print，缺失时保持默认 ----
try
  graphics_toolkit('qt');
catch
  % qt 不可用则维持当前默认后端
end
format short g;
outdir = 'out';
if ~exist(outdir, 'dir'); mkdir(outdir); end

printf('==================================================\n');
printf('实验 3：频域分析与工频闪烁抑制\n');
printf('==================================================\n\n');

%% ---- 3.1 参数设定 ----
FPS      = 30;        % 相机帧率
DURATION = 10;        % 采集时长 s
F_GRID   = 50;        % 工频
F_MOD    = 2*F_GRID;  % 亮度调制为二倍频 = 100Hz
AMP      = 0.06;      % 调制深度（6%）

N = FPS*DURATION;
t = (0:N-1)'/FPS;     % 采样时刻

printf('相机帧率 %.0f fps，采集 %.0f 秒，共 %d 帧\n', FPS, DURATION, N);
printf('工频 %.0f Hz，亮度调制 %.0f Hz\n', F_GRID, F_MOD);
printf('Nyquist 频率 = %.1f Hz\n\n', FPS/2);

%% ---- 3.2 混叠频率计算 ----
k_fold = round(F_MOD/FPS);
F_ALIAS = abs(F_MOD - k_fold*FPS);
printf('--- 3.2 混叠分析 ---\n');
printf('100 / 30 = %.3f，折叠阶数 k = %d\n', F_MOD/FPS, k_fold);
printf('观测拍频 = |%d - %d*%d| = %.1f Hz\n', F_MOD, k_fold, FPS, F_ALIAS);
printf('结论：时域上看到 %.0f Hz 的慢速明暗起伏，而非 100Hz 的快速闪烁。\n', F_ALIAS);
printf('      人眼在 30fps 画面中无法分辨 100Hz，但能清晰看到这个 %.0fHz 拍频。\n\n', F_ALIAS);

%% ---- 3.3 生成含闪烁的亮度序列 ----
phase0 = 0.7;
y_off = 1 + AMP*cos(2*pi*F_MOD*t + phase0) + 0.004*randn(N, 1);
% 对照：无闪烁场景
y_on_theory = 1 + 0*cos(2*pi*F_MOD*t);

%% ---- 3.4 频谱分析 ----
[P_off, f_axis] = p03_amp_spectrum(y_off, FPS);

% 找峰值（排除 DC）
idx = find(f_axis > 0.5 & f_axis < FPS/2);
[pmax, imax] = max(P_off(idx));
f_peak = f_axis(idx(imax));

printf('--- 3.4 未开启抗闪烁时的频谱 ---\n');
printf('峰值频率 = %.2f Hz（理论 %.1f Hz，误差 %.2f Hz）\n', ...
       f_peak, F_ALIAS, abs(f_peak-F_ALIAS));
printf('峰值幅度 = %.5f\n\n', pmax);

% 打印前 8 个显著频点
printf('%-12s %-12s\n', '频率(Hz)', '幅度');
[~, srt] = sort(P_off(idx), 'descend');
for i = 1:min(5, numel(srt))
  printf('%-12.2f %-12.5f\n', f_axis(idx(srt(i))), P_off(idx(srt(i))));
end
printf('\n');

%% ---- 3.5 曝光时间对闪烁的抑制（sinc 积分模型）---
% 曝光时间内传感器对光强积分：
%   gain(f, T) = |(1/T) * integral_0^T cos(2*pi*f*tau) dtau|
%              = |sinc(f*T)| = |sin(pi*f*T)/(pi*f*T)|
printf('--- 3.5 曝光时间与闪烁抑制 ---\n');
printf('理论：增益 = |sinc(f_mod * T_exp)|，f_mod = %d Hz\n\n', F_MOD);

T_list = [1/50, 1/100, 1/120, 1/200, 1/500, 1/1000, 1/(2*F_MOD)];
printf('%-14s %-12s %-14s %-14s\n', '曝光时间', 'T_exp(ms)', '增益', '衰减(dB)');
for i = 1:numel(T_list)
  Te = T_list(i);
  x = F_MOD*Te;
  if abs(x) < 1e-12
    g = 1;
  else
    g = abs(sin(pi*x)/(pi*x));
  end
  g_safe = max(g, 1e-12);
  db = 20*log10(g_safe);
  printf('1/%-12.0f %-12.2f %-14.3e %-14.1f\n', 1/Te, Te*1000, g, db);
end

printf('\n判读：\n');
printf('  曝光 1/50s = 20ms，正好等于工频周期，积分结果恒为 0 —— 闪烁被完全消除\n');
printf('  曝光 1/100s = 10ms，恒为 0 —— 同样完全消除\n');
printf('  曝光 1/120s = 8.33ms，非整数倍，残留约 19%% 幅值 —— 仍有条纹\n');
printf('这一结论与工程经验一致：抗闪烁首选曝光时间为 1/50s 或 1/100s。\n\n');

%% ---- 3.6 数值验证：真实积分而非解析式 ----
printf('--- 3.6 数值积分交叉验证 ---\n');
Nsub = 5000;   % 每个曝光窗内的积分细分数
printf('%-14s %-16s %-16s\n', '曝光时间', '数值积分增益', '解析式增益');
for i = 1:min(4, numel(T_list))
  Te = T_list(i);
  tau = linspace(0, Te, Nsub)';
  % 对 100Hz 余弦在一个曝光窗内积分
  val = mean(cos(2*pi*F_MOD*tau));
  x = F_MOD*Te;
  ana = sin(pi*x)/(pi*x);
  printf('1/%-12.0f %-16.6f %-16.6f\n', 1/Te, abs(val), abs(ana));
end
printf('\n');

%% ---- 3.7 开启抗闪烁后的频谱 ----
% 开启抗闪烁后曝光固定为 1/50s：f_mod*Te = 2，sinc 增益为 0，调制项被完全消掉
% 残余只剩传感器读出噪声
y_on = 1 + AMP*p03_gain_at(F_MOD, 1/50)*cos(2*pi*F_MOD*t + phase0) ...
         + 0.004*randn(N, 1);
[P_on, f_on] = p03_amp_spectrum(y_on, FPS);
idx2 = find(f_on > 0.5 & f_on < FPS/2);
p_on_max = max(P_on(idx2));

printf('--- 3.7 抗闪烁开启前后对比 ---\n');
printf('未开启：%.1f Hz 处幅度 %.5f\n', f_peak, pmax);
printf('已开启：%.1f Hz 附近最大幅度 %.5f\n', F_ALIAS, p_on_max);
if p_on_max > 0
  printf('衰减量 = %.1f dB\n\n', 20*log10(pmax/p_on_max));
end

%% ---- 3.8 曝光时间扫描的完整曲线 ----
Te_scan = linspace(1/1000, 1/30, 400);
g_scan = zeros(size(Te_scan));
for i = 1:numel(Te_scan)
  x = F_MOD*Te_scan(i);
  g_scan(i) = abs(sin(pi*x)/(pi*x));
end

%% ---- 3.9 绘图 ----
figure('visible', 'off');
subplot(3,1,1);
plot(t, y_off, 'b-'); hold on;
plot(t, 1+zeros(size(t)), 'r--'); hold off;
grid on; xlabel('时间 (s)'); ylabel('平均亮度');
title(sprintf('未开启抗闪烁：时域可见 %.0fHz 拍频起伏', F_ALIAS));
xlim([0 2]);

subplot(3,1,2);
bar(f_axis(idx), P_off(idx), 'facecolor', [0.3 0.5 0.8]);
grid on; xlabel('频率 (Hz)'); ylabel('幅度');
title(sprintf('频谱：峰值位于 %.1f Hz（原始调制为 %d Hz）', f_peak, F_MOD));
xlim([0 FPS/2]);

subplot(3,1,3);
plot(Te_scan*1000, 20*log10(max(g_scan, 1e-12)), 'k-', 'linewidth', 1.4); hold on;
for i = 1:numel(T_list)
  Te = T_list(i);
  x = F_MOD*Te;
  g = abs(sin(pi*x)/(pi*x));
  plot(Te*1000, 20*log10(max(g,1e-12)), 'ro', 'markersize', 7, 'markerfacecolor', 'r');
end
hold off; grid on;
xlabel('曝光时间 (ms)'); ylabel('100Hz 分量衰减 (dB)');
title('曝光时间对工频闪烁的抑制：20ms 与 10ms 处出现零点');
ylim([-80 5]);

try
  print(gcf, fullfile(outdir, 'exp03_flicker.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp03_flicker.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 3 完成。\n');
printf('硬件侧待补：用实际板端在 50Hz 光源下录流，导出 Y 均值序列，与本节仿真结果比对。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p03_amp_spectrum.m、p03_gain_at.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
