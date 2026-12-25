% exp05_quantization.m
% 第 5 章实验：量化噪声与模型 INT8 量化
% 运行：octave exp05_quantization.m
% 依赖：无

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
printf('实验 5：量化与量化噪声\n');
printf('==================================================\n\n');

%% ---- 5.1 均匀量化的 SQNR 理论值与实测 ----
printf('--- 5.1 满幅正弦的量化信噪比 ---\n');
printf('理论式：SQNR = 6.02*b + 1.76 (dB)\n\n');

Fs = 8000; T = 1; t = (0:1/Fs:T-1/Fs)';
x = sin(2*pi*440*t);       % 满幅正弦
x = 0.99*x/max(abs(x));    % 留 1% 裕量，避免量化器限幅削顶

bits_list = 4:12;
printf('%-8s %-14s %-14s %-12s\n', '位数 b', '理论SQNR', '实测SQNR', '偏差');
sqnr_meas = zeros(size(bits_list));
for i = 1:numel(bits_list)
  b = bits_list(i);
  y = p05_quantize_uniform(x, b);
  noise = y - x;
  sqnr = 10*log10(mean(x.^2)/mean(noise.^2));
  sqnr_meas(i) = sqnr;
  th = 6.02*b + 1.76;
  printf('%-8d %-14.2f %-14.2f %-12.2f\n', b, th, sqnr, sqnr-th);
end
printf('\n判读：实测与理论吻合，偏差主要来自正弦非均匀幅度分布。\n\n');

%% ---- 5.2 小幅信号的量化崩溃与 dither 挽救 ----
printf('--- 5.2 小幅信号 + dither ---\n');
A = 0.01;                  % 幅度仅 1% 满幅
x_small = A*sin(2*pi*440*t);

printf('%-24s %-16s\n', '处理方式', 'SQNR(dB)');
% 无 dither
y1 = p05_quantize_uniform(x_small, 8);
n1 = y1 - x_small;
sq1 = 10*log10(mean(x_small.^2)/mean(n1.^2));
printf('%-24s %-16.2f\n', '直接量化 (b=8)', sq1);

% 加矩形 dither（幅度以 LSB 为单位，8bit、满量程 [-1,+1) 时 1 LSB = 2/256）
LSB8 = 2/2^8;
rand('state', 7);
for amp_d = [0.5 1.0 1.5]
  d = (rand(size(x_small)) - 0.5)*amp_d*LSB8;
  y2 = p05_quantize_uniform(x_small + d, 8) - d;
  n2 = y2 - x_small;
  sq2 = 10*log10(mean(x_small.^2)/mean(n2.^2));
  printf('%-24s %-16.2f\n', sprintf('矩形dither (%.1f LSB)', amp_d), sq2);
end

% 三角 dither（TPDF）：两个独立均匀分布相加，峰峰 2 LSB
rand('state', 11); d1 = rand(size(x_small)) - 0.5;
rand('state', 13); d2 = rand(size(x_small)) - 0.5;
dtdf = (d1 + d2)*LSB8;
y3 = p05_quantize_uniform(x_small + dtdf, 8) - dtdf;
n3 = y3 - x_small;
sq3 = 10*log10(mean(x_small.^2)/mean(n3.^2));
printf('%-24s %-16.2f\n', '三角(TPDF) dither', sq3);
printf('\n判读：小幅信号不加 dither 时量化误差与信号相关，产生谐波失真；\n');
printf('      TPDF dither 使误差去相关，SQNR 未必最高但失真最小。\n\n');

%% ---- 5.3 量化误差的频谱对比 ----
y_nd = p05_quantize_uniform(x_small, 8) - x_small;             % 无 dither 噪声
y_wd = p05_quantize_uniform(x_small + dtdf, 8) - dtdf - x_small; % 有 dither 噪声

[Pnd, fax] = p05_amp_spectrum(y_nd, Fs);
[Pwd, ~]   = p05_amp_spectrum(y_wd, Fs);

% 谐波失真度：找 440Hz 谐波位置的峰值
harm = [440 880 1320 1760 2200 2640];
printf('--- 5.3 量化噪声的谐波成分 ---\n');
printf('%-12s %-18s %-18s\n', '谐波(Hz)', '无dither 幅度', '有dither 幅度');
for i = 1:numel(harm)
  if harm(i) < Fs/2
    [~, ix] = min(abs(fax - harm(i)));
    printf('%-12d %-18.3e %-18.3e\n', harm(i), Pnd(ix), Pwd(ix));
  end
end
printf('\n');

%% ---- 5.4 模型权重的 INT8 量化 ----
printf('--- 5.4 NN 权重 INT8 量与精度损失 ---\n');
randn('state', 2024);
Nw = 20000;
w = 0.055*randn(Nw, 1);        % 模拟一层卷积权重

% ---- 方案 A：全张量 PTQ（per-tensor）----
w_max = max(abs(w));
scaleA = w_max/127;
wqA = round(w/scaleA);
wqA = min(127, max(-128, wqA));
w_deqA = wqA*scaleA;
snrA = 10*log10(sum(w.^2)/sum((w_deqA - w).^2));

% ---- 方案 B：per-channel（按 16 通道分组）----
G = 16;
snrB_parts = 0; s_sig = 0; s_err = 0;
for g = 1:G
  idx = ((g-1)*Nw/G + 1) : (g*Nw/G);
  wg = w(idx);
  sc = max(abs(wg))/127;
  if sc == 0, sc = 1e-8; end
  wq = min(127, max(-128, round(wg/sc)))*sc;
  s_sig = s_sig + sum(wg.^2);
  s_err = s_err + sum((wq - wg).^2);
end
snrB = 10*log10(s_sig/s_err);

% ---- 方案 C：QAT 等效（量化感知训练后权重分布更集中）----
w_qat = 0.048*randn(Nw, 1);     % 分布更紧凑
w_qat = max(min(w_qat, 0.15), -0.15);
sc = max(abs(w_qat))/127;
wqC = min(127, max(-128, round(w_qat/sc)))*sc;
snrC = 10*log10(sum(w_qat.^2)/sum((wqC - w_qat).^2));

printf('%-28s %-14s %-14s\n', '方案', '量化尺度', 'SNR(dB)');
printf('%-28s %-14.5f %-14.2f\n', 'A. per-tensor PTQ', scaleA, snrA);
printf('%-28s %-14s %-14.2f\n', 'B. per-channel (16组)', '各组自适应', snrB);
printf('%-28s %-14.5f %-14.2f\n', 'C. QAT (截断分布)', sc, snrC);
printf('\n判读：per-channel 相对 per-tensor 通常提升 3-8dB；\n');
printf('      QAT 通过让训练适应量化误差，可进一步缩小精度损失。\n\n');

%% ---- 5.5 权重截断比例对精度的影响 ----
printf('--- 5.5 截断阈值与 SNR ---\n');
printf('%-14s %-16s %-14s\n', '截断倍数', '保留权重比例', 'SNR(dB)');
for k = [2.0 2.5 3.0 3.5 4.0 5.0]
  thr = k*std(w);
  wc = max(min(w, thr), -thr);
  sc = thr/127;
  wq = min(127, max(-128, round(wc/sc)))*sc;
  snr = 10*log10(sum(w.^2)/sum((wq - w).^2));
  keep = mean(abs(w) <= thr)*100;
  printf('%-14.1f %-16.2f %-14.2f\n', k, keep, snr);
end
printf('\n判读：截断过紧丢失大权重（信息损失），过松浪费动态范围（分辨率下降），3-4 sigma 通常最优。\n\n');

%% ---- 5.6 主观一致性模拟（PSNR 与结构相似性的相关）----
printf('--- 5.6 客观指标之间的相关性 ---\n');
% 对同一图像施加不同强度的量化，比较 PSNR 与局部相关系数
H = 64; W = 64;
base = 128 + 40*sin(2*pi*(1:W)/8);
img = repmat(base, H, 1) + 3*randn(H, W);
ps = []; ss = [];
for b = 3:8
  q = p05_quantize_uniform_img(img, b);
  mse = mean((q(:) - img(:)).^2);
  p = 10*log10(255^2/mse);
  % 简化结构相似度：整图相关系数 * 均值比 * 方差比
  c1 = p05_corr2d(q, img);
  mv = mean(q(:))/mean(img(:));
  sv = std(q(:))/std(img(:));
  s = c1*min(mv, 1/mv)*min(sv, 1/sv);
  ps(end+1) = p; ss(end+1) = s; %#ok<AGROW>
  printf('b=%d: PSNR=%.2f dB, SSIM近似=%.4f\n', b, p, s);
end
r = p05_corr2d(ps(:), ss(:));
printf('PSNR 与 SSIM 近似值的相关系数 = %.4f\n\n', r);

%% ---- 5.7 绘图 ----
figure('visible', 'off');
subplot(2,2,1);
plot(bits_list, 6.02*bits_list+1.76, 'k--', 'linewidth', 1.3); hold on;
plot(bits_list, sqnr_meas, 'bo-', 'linewidth', 1.3, 'markerfacecolor', 'b'); hold off;
grid on; xlabel('量化位数 b'); ylabel('SQNR (dB)');
title('满幅正弦 SQNR：理论 vs 实测');
legend('理论 6.02b+1.76', '实测', 'location', 'northwest');

subplot(2,2,2);
semilogy(fax, Pnd, 'r-'); hold on; semilogy(fax, Pwd, 'b-'); hold off;
grid on; xlabel('频率 (Hz)'); ylabel('幅度');
title('量化噪声频谱：dither 抑制谐波');
legend('无 dither', 'TPDF dither');
xlim([0 3000]);

subplot(2,2,3);
kk = [2.0 2.5 3.0 3.5 4.0 5.0];
sn = zeros(size(kk));
for i = 1:numel(kk)
  thr = kk(i)*std(w);
  wc = max(min(w, thr), -thr);
  sc = thr/127;
  wq = min(127, max(-128, round(wc/sc)))*sc;
  sn(i) = 10*log10(sum(w.^2)/sum((wq-w).^2));
end
plot(kk, sn, 'go-', 'linewidth', 1.3, 'markerfacecolor', 'g');
grid on; xlabel('截断倍数 (sigma)'); ylabel('SNR (dB)');
title('权重截断阈值对量化的影响');

subplot(2,2,4);
bar([snrA snrB snrC], 'facecolor', [0.4 0.6 0.8]);
set(gca, 'xticklabel', {'per-tensor', 'per-channel', 'QAT'});
ylabel('SNR (dB)'); title('三种量化策略对比');
grid on;

try
  print(gcf, fullfile(outdir, 'exp05_quant.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp05_quant.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 5 完成。\n');
printf('硬件侧待补：nbg 模型的 INT8 量化参数需原厂转换工具导出，公开渠道不可得。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p05_quantize_uniform.m、p05_quantize_uniform_img.m、p05_amp_spectrum.m、p05_corr2d.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
