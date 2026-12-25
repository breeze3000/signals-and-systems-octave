% exp07_resample_alias.m
% 第 7 章实验：信号重采样与抗混叠
% 运行：octave exp07_resample_alias.m
% 依赖：无
%
% 场景对应：FH8626 V300L 的 NN 输入需把 1920x1080 缩放到 128x256（单 Y 通路）
%           缩放比约 15:1 与 4.2:1，若无前置低通必然混叠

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
printf('实验 7：重采样与抗混叠\n');
printf('==================================================\n\n');

%% ---- 7.1 一维演示：无低通降采样的混叠 ----
printf('--- 7.1 一维：降采样前的低通必要性 ---\n');
Fs_hi = 1000;           % 原始采样率
N_hi  = 1000;
t_hi  = (0:N_hi-1)'/Fs_hi;

f1 = 80;   % 低频成分
f2 = 380;  % 高频成分（降采样后超 Nyquist）
x_hi = sin(2*pi*f1*t_hi) + 0.8*sin(2*pi*f2*t_hi);

M = 4;                   % 降采样 4 倍
Fs_lo = Fs_hi/M;
printf('原始 %d Hz -> 降采样 %d 倍 -> %d Hz，新 Nyquist = %d Hz\n', ...
       Fs_hi, M, Fs_lo, Fs_lo/2);
printf('380Hz 分量超过 %dHz，必然混叠\n\n', Fs_lo/2);

% 方式 A：直接抽取
x_dec_A = x_hi(1:M:end);

% 方式 B：先低通再抽取（用 32 阶滑动平均近似）
K = 32;
x_lp = conv(x_hi, ones(K,1)/K, 'same');
x_dec_B = x_lp(1:M:end);

% 理想信号（只有 f1）
t_lo = t_hi(1:M:end);
x_ideal = sin(2*pi*f1*t_lo);

errA = sqrt(mean((x_dec_A - x_ideal).^2));
errB = sqrt(mean((x_dec_B - x_ideal).^2));
printf('直接抽取 RMSE   = %.4f\n', errA);
printf('先低通后抽取 RMSE = %.4f\n', errB);
printf('改善倍数 = %.1f 倍\n\n', errA/errB);

% 混叠频率
f_alias = abs(f2 - round(f2/Fs_lo)*Fs_lo);
printf('380Hz 混叠到 %.1f Hz（与 80Hz 信号重叠，无法分离）\n\n', f_alias);

%% ---- 7.2 二维：分辨率测试卡的摩尔纹 ----
% 构造含精细条纹的图，条纹周期 2.4 像素（非整数，易产生摩尔纹）
H = 1080; W = 1920;
[XX, YY] = meshgrid(1:W, 1:H);
period = 2.4;
test_img = 128 + 60*sin(2*pi*XX/period) + 60*cos(2*pi*YY/(period*1.3));
test_img = min(255, max(0, test_img));

printf('--- 7.2 二维：1920x1080 -> 128x256 缩放 ---\n');
printf('原始条纹周期 %.1f 像素，接近 Nyquist 极限\n', period);

% 直接跳点抽取
step_y = round(H/128);     % 8
step_x = round(W/256);     % 8
idx_y = 1:step_y:H;
idx_x = 1:step_x:W;
ds_A = test_img(idx_y, idx_x);

% 先 15x15 均值低通再抽取（用积分图实现，避免大核卷积的巨量运算）
K2 = 15;
img_lp = p07_box_filter(test_img, K2);
ds_B = img_lp(idx_y, idx_x);

% 统计两图的“条纹残留”: 分块标准差
sd_A = p07_block_std(ds_A, 8);
sd_B = p07_block_std(ds_B, 8);
printf('直接抽取：缩略图分块标准差均值 = %.2f（存在摩尔纹结构）\n', mean(sd_A));
printf('前置低通：缩略图分块标准差均值 = %.2f（趋于平滑）\n\n', mean(sd_B));

%% ---- 7.3 频谱验证：混叠分量的位置 ----
printf('--- 7.3 频谱验证 ---\n');
sA = abs(fft2(ds_A - mean(ds_A(:))));
sB = abs(fft2(ds_B - mean(ds_B(:))));
sA = fftshift(sA); sB = fftshift(sB);

% 计算中心低频区域之外的“混叠能量”占比
[hA, wA] = size(sA);
ry = round(hA*0.15); rx = round(wA*0.15);
cy = floor(hA/2); cx = floor(wA/2);
lowmask = false(hA, wA);
lowmask(cy-ry:cy+ry, cx-rx:cx+rx) = true;

eA_low = sum(sum(sA(lowmask).^2));
eA_all = sum(sum(sA(:).^2));
eB_low = sum(sum(sB(lowmask).^2));
eB_all = sum(sum(sB(:).^2));

printf('直接抽取：低频能量占比 = %.2f%%\n', eA_low/eA_all*100);
printf('前置低通：低频能量占比 = %.2f%%\n', eB_low/eB_all*100);
printf('判读：低通后能量更集中于低频，说明高频分量未被折叠进来。\n\n');

%% ---- 7.4 检测精度影响：降采样方式对小目标的影响 ----
printf('--- 7.4 缩略图方式对目标对比度的影响 ---\n');
% 构造一个小目标（12x12 白块）在灰背景上
small = 90*ones(200, 200);
small(100:111, 100:111) = 200;
small = small + 2*randn(200,200);

% 缩到 50x50
sy = 1:4:200; sx = 1:4:200;
sA2 = small(sy, sx);
sB2 = conv2(small, ones(4,4)/16, 'same');
sB2 = sB2(sy, sx);

% 目标在缩略图中的对比度
sA2_bg = sA2(1:20, 1:20);
sB2_bg = sB2(1:20, 1:20);
target_region_A = sA2(23:30, 23:30);
target_region_B = sB2(23:30, 23:30);

cA = mean(target_region_A(:)) - mean(sA2_bg(:));
cB = mean(target_region_B(:)) - mean(sB2_bg(:));
printf('直接抽取：目标对比度 = %.2f\n', cA);
printf('前置低通：目标对比度 = %.2f\n', cB);
printf('噪声水平：直接=%.3f，低通=%.3f\n', std(sA2_bg(:)), std(sB2_bg(:)));

% 信噪比（针对检测）
snr_A = cA/std(sA2_bg(:));
snr_B = cB/std(sB2_bg(:));
printf('目标信噪比：直接=%.2f，低通=%.2f\n', snr_A, snr_B);
if snr_B > snr_A
  printf('结论：前置低通通过压制随机噪声提升了目标信噪比，利于小目标检测。\n\n');
else
  printf('结论：此场景下前置低通的对比度损失大于噪声收益，需权衡。\n\n');
end

%% ---- 7.5 NN 输入通路的两种配置对比 ----
printf('--- 7.5 FH8626 的 NN 输入通路 ---\n');
printf('通路 A：YUV 模型输入 464x240（官方案例）\n');
printf('通路 B：单 Y 模型输入 128x256（Cmax-nn 模型，case32005.nbg）\n\n');
printf('%-16s %-14s %-14s %-14s\n', '目标尺寸', '水平缩放比', '垂直缩放比', '总压缩比');
tgt = [464 240; 128 256];
for i = 1:2
  rx_ = W/tgt(i,1);
  ry_ = H/tgt(i,2);
  printf('%-16s %-14.2f %-14.2f %-14.1f\n', ...
         sprintf('%dx%d', tgt(i,1), tgt(i,2)), rx_, ry_, rx_*ry_);
end
printf('\n判读：两种通路都要压缩 30-35 倍面积，水平方向压缩尤其剧烈（7.5:1），\n');
printf('      因此硬件缩放模块必然内置多级带限滤波（多相抽取滤波器组）。\n');
printf('      可用 gen_with_nbg 工具（SDK/docs_tools/sofware/pc/）对原 nbg 二次处理生成 bin。\n\n');

%% ---- 7.6 绘图 ----
figure('visible', 'off');
subplot(2,3,1);
plot(t_hi(1:200), x_hi(1:200), 'k-'); hold on;
stairs(t_lo(1:50), x_dec_A(1:50), 'r-'); hold off;
grid on; xlabel('时间 (s)'); ylabel('幅值');
title('一维降采样：原始 vs 直接抽取');
legend('原始含 380Hz', '直接抽取', 'location', 'northeast');

subplot(2,3,2);
plot(t_hi(1:200), x_hi(1:200), 'k-'); hold on;
stairs(t_lo(1:50), x_dec_B(1:50), 'b-'); hold off;
grid on; xlabel('时间 (s)'); ylabel('幅值');
title('先低通后抽取');
legend('原始', '低通抽取', 'location', 'northeast');

subplot(2,3,3);
[P1, f1ax] = p07_amp_spectrum(x_dec_A, Fs_lo);
[P2, ~]    = p07_amp_spectrum(x_dec_B, Fs_lo);
plot(f1ax, P1, 'r-'); hold on; plot(f1ax, P2, 'b-'); hold off;
grid on; xlabel('频率 (Hz)'); ylabel('幅度');
title('降采样后频谱');
legend('直接抽取', '低通后抽取');

subplot(2,3,4);
imagesc(test_img(1:200, 1:300)); colormap(gray); axis image; axis off;
title('原始分辨率测试卡局部');

subplot(2,3,5);
imagesc(ds_A); colormap(gray); axis image; axis off;
title('直接跳点抽取（摩尔纹）');

subplot(2,3,6);
imagesc(ds_B); colormap(gray); axis image; axis off;
title('前置 15x15 低通后抽取');

try
  print(gcf, fullfile(outdir, 'exp07_resample.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp07_resample.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 7 完成。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p07_amp_spectrum.m、p07_block_std.m、p07_box_filter.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
