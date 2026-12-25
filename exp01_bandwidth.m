% exp01_bandwidth.m
% 第 1 章实验：采样定理与 MIPI 带宽核算
% 运行：octave exp01_bandwidth.m
% 依赖：无（仅使用 Octave 核心函数）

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
printf('实验 1：采样定理与 MIPI 带宽核算\n');
printf('==================================================\n\n');

%% ---- 1.1 三档 Sensor 配置的像素率与接口带宽 ----
printf('--- 1.1 接口带宽核算 ---\n');
printf('规格来源：RT-Thread 官方 FH8626V300 上手指南 VI 章节\n\n');

% 列：名称, 宽, 高, 帧率, 位深(bpp)
cfg_name = {'单路 1920x1080@30fps'; '双路 1920x1080@15fps'; '幅面 2304x1296@12.5fps'};
cfg_w    = [1920; 1920; 2304];
cfg_h    = [1080; 1080; 1296];
cfg_fps  = [30;   15;   12.5];
cfg_bpp  = [10;   10;   10];   % Bayer RAW 位宽

LANE_BW = 1500;   % 单 lane 上限 1.5 Gbps
N_LANE  = 2;      % 典型 2 lane

printf('%-24s %10s %12s %12s %12s %10s\n', ...
       '配置', '像素率', '原始码率', '单lane需求', '链路利用率', '裕量(dB)');
printf('%-24s %10s %12s %12s %12s %10s\n', ...
       '', 'Mpx/s', 'Mbps', 'Mbps', '%', '20log');

for i = 1:numel(cfg_w)
  pixrate  = cfg_w(i)*cfg_h(i)*cfg_fps(i)/1e6;      % Mpx/s
  raw_mbps = pixrate*cfg_bpp(i);                    % Mbps
  per_lane = raw_mbps/N_LANE;
  util     = per_lane/LANE_BW*100;
  margin   = 20*log10(LANE_BW/per_lane);
  printf('%-24s %10.2f %12.1f %12.1f %11.1f%% %10.1f\n', ...
         cfg_name{i}, pixrate, raw_mbps, per_lane, util, margin);
end

printf('\n判读：三档配置单 lane 需求均远低于 1.5Gbps 上限，\n');
printf('      MIPI 物理层不是系统瓶颈，瓶颈在 DDR2 带宽与编码器吞吐。\n\n');

%% ---- 1.2 内置 DDR2 缓冲可容纳帧数 ----
printf('--- 1.2 64MB DDR2 可容纳帧数 ---\n');
DDR_MB = 64;
% YUV422 每像素 2 字节
frame_mb = 1920*1080*2/1024/1024;
printf('单帧 1920x1080 YUV422 占 %.2f MB\n', frame_mb);
printf('64MB DDR2 理论可存 %.1f 帧（实际需扣除固件、模型、码流缓冲）\n', ...
       DDR_MB/frame_mb);
printf('若 NN 模型占用 4MB、固件占用 8MB，剩余 %.1f 帧\n\n', ...
       (DDR_MB-12)/frame_mb);

%% ---- 1.3 采样定理：欠采样导致的频率混叠 ----
printf('--- 1.3 采样定理与混叠频率计算 ---\n');

f_sig = 15;     % 真实信号频率 Hz
fs_tab = [100, 60, 40, 25, 20, 12];

printf('%-10s %-12s %-14s %-10s\n', '采样率', 'Nyquist', '是否满足', '观测频率');
for k = 1:numel(fs_tab)
  fs = fs_tab(k);
  fny = fs/2;
  ok = f_sig < fny;
  if ok
    f_obs = f_sig;
  else
    % 混叠：折叠到 [0, fny]
    f_obs = abs(f_sig - round(f_sig/fs)*fs);
  end
  if ok, s_ok = '是'; else, s_ok = '否(混叠)'; end
  printf('%-10.1f %-12.1f %-14s %-10.2f\n', fs, fny, s_ok, f_obs);
end
printf('\n判读：25Hz 采样 15Hz 信号，观测到 10Hz —— 混叠无法从数据中恢复。\n');
printf('      这就是 MIPI 欠带宽时画面出现低频滚动条纹的机理。\n\n');

%% ---- 1.4 重建误差可视化 ----
t_true = (0:0.0005:0.4)';
x_true = sin(2*pi*f_sig*t_true);

figure('visible', 'off');
subplot(2,1,1);
fs1 = 100; t1 = (0:1/fs1:0.4)'; x1 = sin(2*pi*f_sig*t1);
plot(t_true, x_true, 'k-', 'linewidth', 1.2); hold on;
stem(t1, x1, 'b', 'filled'); hold off;
grid on; xlabel('时间 (s)'); ylabel('幅值');
title(sprintf('满足采样定理：fs=%d Hz > 2*%d Hz', fs1, f_sig));
legend('原始信号', '采样点', 'location', 'northeast');

subplot(2,1,2);
fs2 = 25; t2 = (0:1/fs2:0.4)'; x2 = sin(2*pi*f_sig*t2);
plot(t_true, x_true, 'k-', 'linewidth', 1.2); hold on;
stem(t2, x2, 'r', 'filled');
t_re = (0:0.0005:0.4)';
plot(t_re, sin(2*pi*10*t_re), 'm--', 'linewidth', 1.2); hold off;
grid on; xlabel('时间 (s)'); ylabel('幅值');
title(sprintf('欠采样：fs=%d Hz，15Hz 信号被感知为 10Hz', fs2));
legend('原始 15Hz', '采样点', '重建出的 10Hz', 'location', 'northeast');

try
  print(gcf, fullfile(outdir, 'exp01_sampling.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp01_sampling.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

%% ---- 1.5 实验记录表 ----
printf('--- 1.5 需在硬件侧补充的实测项 ---\n');
printf('1. 用差分探头实测 MIPI CLK 频率，与标称 750MHz 比对，偏差应 < 2%%\n');
printf('2. 把 sensor 配置到超带宽档位，记录串口丢帧告警与花屏现象\n');
printf('3. 记录 64MB DDR2 在双路 + NN 场景下的实际剩余可用量\n\n');

printf('实验 1 完成。\n');
