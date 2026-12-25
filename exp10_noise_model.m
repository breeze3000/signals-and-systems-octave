% exp10_noise_model.m
% 第 10 章实验：随机信号与噪声抑制
% 运行：octave exp10_noise_model.m
% 依赖：无
%
% 核心：CMOS 传感器噪声模型 sigma^2 = K*mu + sigma_read^2
%       第一项（散粒噪声）与信号成正比，第二项（读出噪声）为常数
%       硬件 ISP 必须先建模，才能做噪声自适应降噪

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
printf('实验 10：随机信号与噪声抑制\n');
printf('==================================================\n\n');

%% ---- 10.1 生成的噪声模型真值 ----
printf('--- 10.1 噪声模型参数（本次实验的"真实"参数）---\n');
K_TRUE      = 0.85;      % 散粒噪声增益系数
SIG_READ    = 2.10;      % 读出噪声 (DN)
printf('sigma^2 = %.2f * mu + %.2f^2\n', K_TRUE, SIG_READ);
printf('即 sigma^2 = %.2f * mu + %.4f\n\n', K_TRUE, SIG_READ^2);

%% ---- 10.2 逐亮度采样 ----
printf('--- 10.2 逐亮度统计 ---\n');
mu_levels = 4:8:252;
N_SAMPLE  = 400;           % 每个亮度采样 400 个像素（模拟平坦区）

randn('state', 2025);
var_meas = zeros(size(mu_levels));
sigma_meas = zeros(size(mu_levels));

printf('%-10s %-14s %-14s %-14s\n', '均值 mu', '实测 var', '理论 var', '相对误差(%)');
for i = 1:numel(mu_levels)
  mu = mu_levels(i);
  sigma = sqrt(K_TRUE*mu + SIG_READ^2);
  samples = mu + sigma*randn(N_SAMPLE, 1);
  samples = min(255, max(0, samples));      % 饱和截断
  v = var(samples);
  var_meas(i) = v;
  s = std(samples);
  sigma_meas(i) = s;
  th = K_TRUE*mu + SIG_READ^2;
  printf('%-10d %-14.3f %-14.3f %-14.2f\n', mu, v, th, (v-th)/th*100);
end
printf('\n注意：mu 接近 255 的采样点被 min/max 截断（饱和），实测方差略低于理论值，\n');
printf('      这是真实 Sensor 的行为，判读时应把高亮端误差归因于饱和而非模型失效。\n\n');

%% ---- 10.3 最小二乘拟合恢复 K 与 sigma_read ----
printf('--- 10.3 线性拟合恢复参数 ---\n');
p = polyfit(mu_levels(:), var_meas(:), 1);   % var = p(1)*mu + p(2)
K_est = p(1);
sread_est = sqrt(max(0, p(2)));

printf('拟合结果：K = %.4f，sigma_read = %.4f DN\n', K_est, sread_est);
printf('真值对比：K = %.4f，sigma_read = %.4f DN\n', K_TRUE, SIG_READ);
printf('K 相对误差 = %.2f%%，sigma_read 相对误差 = %.2f%%\n', ...
       (K_est-K_TRUE)/K_TRUE*100, (sread_est-SIG_READ)/SIG_READ*100);

% 拟合优度 R^2
yfit = polyval(p, mu_levels(:));
SStot = sum((var_meas(:) - mean(var_meas)).^2);
SSres = sum((var_meas(:) - yfit).^2);
R2 = 1 - SSres/SStot;
printf('拟合 R^2 = %.5f\n\n', R2);

%% ---- 10.4 噪声自适应降噪：固定强度 vs 自适应 ----
printf('--- 10.4 噪声水平驱动的自适应降噪 ---\n');
% 构造两区域图：左半暗区(mu=30)，右半亮区(mu=200)
H = 128; W = 256;
img = zeros(H, W);
img(:, 1:W/2)   = 30;
img(:, W/2+1:W) = 200;
noisy = img;
noisy(:, 1:W/2)   = 30  + sqrt(K_TRUE*30  + SIG_READ^2)*randn(H, W/2);
noisy(:, W/2+1:W) = 200 + sqrt(K_TRUE*200 + SIG_READ^2)*randn(H, W/2);
noisy = min(255, max(0, noisy));

% 固定强度高斯滤波 (sigma=1.2)
g1 = p10_gauss_kernel(1.2);
dn_fix = conv2(noisy, g1, 'same');

% 三档强度的滤波结果（一次做完，后面按噪声水平融合）
ks_list = [0.8 1.4 2.2];
buf = cell(1, numel(ks_list));
for i = 1:numel(ks_list)
  buf{i} = conv2(noisy, p10_gauss_kernel(ks_list(i)), 'same');
end

% 用 9x9 局部均值查噪声曲线，得到该位置的噪声 sigma
m_loc = p10_box_filter(noisy, 9);
s_loc = sqrt(max(0, K_est*m_loc + sread_est^2));

% 噪声水平归一化到 [0,1]：3DN（近暗场）→0，15DN（高亮）→1
t = (s_loc - 3.0) / (15.0 - 3.0);
t = min(1, max(0, t));

% B 样条权重做三档插值：噪声大则偏向强滤波
w1 = (1-t).^2;
w2 = 2*t.*(1-t);
w3 = t.^2;
dn_adp = w1.*buf{1} + w2.*buf{2} + w3.*buf{3};

% 评价
en_in_d  = std(reshape(noisy(:, 10:W/2-10), [], 1));
en_fix_d = std(reshape(dn_fix(:, 10:W/2-10), [], 1));
en_adp_d = std(reshape(dn_adp(:, 10:W/2-10), [], 1));
en_in_b  = std(reshape(noisy(:, W/2+10:W-10), [], 1));
en_fix_b = std(reshape(dn_fix(:, W/2+10:W-10), [], 1));
en_adp_b = std(reshape(dn_adp(:, W/2+10:W-10), [], 1));

printf('%-16s %-16s %-16s %-16s\n', '区域', '原始噪声', '固定强度滤波', '自适应滤波');
printf('%-16s %-16.3f %-16.3f %-16.3f\n', '暗区 (mu=30)', en_in_d, en_fix_d, en_adp_d);
printf('%-16s %-16.3f %-16.3f %-16.3f\n', '亮区 (mu=200)', en_in_b, en_fix_b, en_adp_b);
printf('\n降噪比（原始/滤波后，越大越强）：\n');
printf('  固定强度：暗区 %.2f 倍，亮区 %.2f 倍 -> 强弱不一致\n', ...
       en_in_d/en_fix_d, en_in_b/en_fix_b);
printf('  自适应  ：暗区 %.2f 倍，亮区 %.2f 倍 -> 按噪声水平归一\n\n', ...
       en_in_d/en_adp_d, en_in_b/en_adp_b);

%% ---- 10.5 固定模式噪声 FPN 与暗场标定 ----
printf('--- 10.5 暗场 FPN 标定 ---\n');
Hf = 120; Wf = 160;
NFRAME = 30;
% 每个像素有固定的偏置（FPN）叠加独立噪声
randn('state', 777);
fpn = 1.8*randn(Hf, Wf);             % 固定模式分量
dark_frames = zeros(Hf, Wf, NFRAME);
for f = 1:NFRAME
  dark_frames(:,:,f) = 6 + fpn + SIG_READ*randn(Hf, Wf);   % 暗场均值 6 DN
end

dark_mean = mean(dark_frames, 3);     % 30 帧平均得到 FPN 标定值
dark_std  = squeeze(std(dark_frames, 0, 3));   % 每像素时域标准差 = 读出噪声

printf('FPN 载体 (均值图) 的空间标准差 = %.3f DN\n', std(dark_mean(:)));
printf('单帧空间标准差 = %.3f DN\n', std(reshape(dark_frames(:,:,1), [], 1)));
printf('30 帧平均后残余随机噪声理论值 = %.3f DN\n', SIG_READ/sqrt(NFRAME));
printf('实测时域标准差均值 = %.3f DN（应接近读出噪声 %.2f）\n\n', ...
       mean(dark_std(:)), SIG_READ);

% 校正效果
frame1 = dark_frames(:,:,1);
corr1 = frame1 - dark_mean + mean(dark_mean(:));
printf('校正前空间标准差 = %.3f DN\n', std(frame1(:)));
printf('校正后空间标准差 = %.3f DN\n', std(corr1(:)));
printf('FPN 抑制率 = %.1f%%\n\n', (1 - std(corr1(:))/std(frame1(:)))*100);

%% ---- 10.6 坏点检测与校正 ----
printf('--- 10.6 坏点（Defect Pixel）检测 ---\n');
img_dp = 120 + 3*randn(Hf, Wf);
% 注入 12 个坏点（3 个过亮，9 个过暗）
rand('state', 31);
bx = randi(Wf, 12, 1); by = randi(Hf, 12, 1);
for i = 1:12
  if i <= 3
    img_dp(by(i), bx(i)) = 250;      % hot pixel
  else
    img_dp(by(i), bx(i)) = 5;        % dead pixel
  end
end

% 中值法检测：像素与其 3x3 邻域中值偏差过大则判为坏点
med = p10_medfilt3x3(img_dp);
dev = abs(img_dp - med);
thr_dp = 5*std(img_dp(:));
mask_dp = dev > thr_dp;

printf('检测阈值 = %.2f DN（5 sigma）\n', thr_dp);
printf('检出坏点数 = %d（注入 12 个）\n', sum(mask_dp(:)));

% 校正：用邻域中值替换
img_corr = img_dp;
img_corr(mask_dp) = med(mask_dp);
printf('校正后最大偏差 = %.2f DN\n', max(abs(img_corr(:) - 120)));
printf('校正前最大偏差 = %.2f DN\n\n', max(abs(img_dp(:) - 120)));

%% ---- 10.7 时域平均降噪的信噪比增益 ----
printf('--- 10.7 多帧平均的 SNR 增益 ---\n');
printf('理论：N 帧平均使随机噪声降至 1/sqrt(N)，SNR 提升 10*log10(N) dB\n\n');
printf('%-10s %-16s %-16s %-14s\n', '帧数 N', '噪声(std)', '理论值', 'SNR增益(dB)');
base_sig = 100 + 6*randn(Hf, Wf);
acc = zeros(Hf, Wf);
for n = 1:32
  acc = acc + (100 + 6*randn(Hf, Wf));
  if ismember(n, [1 2 4 8 16 32])
    m_ = acc/n;
    ns = std(m_(:));
    printf('%-10d %-16.3f %-16.3f %-14.2f\n', n, ns, 6/sqrt(n), 10*log10(n));
  end
end
printf('\n注意：AOV 睡下期间不做多帧平均（无新帧），此方法仅适用于可缓存场景。\n\n');

%% ---- 10.8 绘图 ----
figure('visible', 'off');
subplot(2,3,1);
plot(mu_levels, var_meas, 'bo', 'markerfacecolor', 'b'); hold on;
mm = linspace(0, 255, 100);
plot(mm, K_est*mm + sread_est^2, 'r-', 'linewidth', 1.5);
plot(mm, K_TRUE*mm + SIG_READ^2, 'k--', 'linewidth', 1.2); hold off;
grid on; xlabel('像素均值 \mu (DN)'); ylabel('方差 \sigma^2');
title(sprintf('噪声模型拟合 R^2=%.4f', R2));
legend('实测', '拟合', '真值', 'location', 'northwest');

subplot(2,3,2);
imagesc(noisy); colormap(gray); axis image; axis off; title('含噪图（左暗右亮）');

subplot(2,3,3);
imagesc(dn_adp); colormap(gray); axis image; axis off; title('自适应降噪结果');

subplot(2,3,4);
imagesc(dark_mean); colormap(gray); axis image; axis off; title('暗场 30 帧平均（FPN 图样）');
colorbar;

subplot(2,3,5);
imagesc(mask_dp); colormap(gray); axis image; axis off; title('坏点检测掩码');

subplot(2,3,6);
nn = [1 2 4 8 16 32];
gain = 10*log10(nn);
plot(nn, gain, 'go-', 'linewidth', 1.5, 'markerfacecolor', 'g');
grid on; xlabel('平均帧数 N'); ylabel('SNR 增益 (dB)');
title('多帧平均的理论增益');
set(gca, 'xscale', 'log');

try
  print(gcf, fullfile(outdir, 'exp10_noise.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp10_noise.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 10 完成。\n');
printf('硬件侧待补：暗场帧与 FPN 标定表属 ISP IQ 参数（L2 原厂资料），\n');
printf('  公开渠道可获得的替代做法是：遮挡镜头拍 30 帧，用本节算法自建标定表。\n');


%% ================= 辅助函数说明 =================
% 本实验用到的辅助函数已拆为同目录独立文件，便于在 run() 调用下正常解析：
%   p10_gauss_kernel.m   —— 高斯核生成
%   p10_box_filter.m     —— 积分图实现的 k x k 均值滤波
%   p10_medfilt3x3.m     —— 3x3 中值滤波（复制填充边界）
% 说明：Octave 中 run() 执行的脚本，其文件内定义的局部函数不可见，
%       因此不再在本文件内定义，改为独立函数文件。
