% exp02_denoise_tradeoff.m
% 第 2 章实验：卷积与降噪权衡（降噪强度 vs 细节保留）
% 运行：octave exp02_denoise_tradeoff.m
% 依赖：无（双边滤波与高斯核均为本地实现）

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
printf('实验 2：卷积与降噪权衡\n');
printf('==================================================\n\n');

%% ---- 2.1 构造测试图：左半平坦区 + 右半纹理区 ----
H = 96; W = 128;
rng_state = 42;
randn('state', rng_state);   %#ok<RAND> 兼容旧 Octave

img = zeros(H, W);
% 左半：平坦灰面（模拟白墙），右侧：条纹纹理（模拟织物）
for x = 1:W
  if x <= W/2
    img(:, x) = 128;
  else
    img(:, x) = 128 + 35*sin(2*pi*x/4);
  end
end
NOISE_SIGMA = 8;
img_noisy = img + NOISE_SIGMA*randn(H, W);

flat_mask = false(H, W);
flat_mask(:, 1:W/2) = true;
tex_mask = ~flat_mask;
% 去掉边界，避免卷积边界效应污染统计
flat_mask(:, W/2-3:W/2+3) = false;
tex_mask(:, W/2-3:W/2+3) = false;
flat_mask = flat_mask & p02_border_mask(H, W, 4);
tex_mask  = tex_mask  & p02_border_mask(H, W, 4);

printf('测试图: %dx%d，平坦区 %d 像素，纹理区 %d 像素，噪声 sigma=%.1f\n\n', ...
       H, W, sum(flat_mask(:)), sum(tex_mask(:)), NOISE_SIGMA);

%% ---- 2.2 四种滤波器 ----
% (a) 均值 3x3
k3 = ones(3,3)/9;
% (b) 均值 5x5
k5 = ones(5,5)/25;
% (c) 高斯 5x5, sigma=1.2
k_g = p02_gauss_kernel(5, 1.2);

f_mean3 = conv2(img_noisy, k3, 'same');
f_mean5 = conv2(img_noisy, k5, 'same');
f_gauss = conv2(img_noisy, k_g, 'same');
% (d) 双边滤波
f_bilat = p02_bilateral(img_noisy, 2.5, 25);

filters = {img_noisy, f_mean3, f_mean5, f_gauss, f_bilat};
fnames  = {'无滤波', '均值3x3', '均值5x5', '高斯5x5', '双边(r=2.5,sigma=25)'};

%% ---- 2.3 指标计算 ----
% 平坦区噪声 sigma：用局部标准差的中位数，避免结构干扰
% 纹理区细节能量：梯度幅值均值
printf('%-24s %10s %12s %12s\n', '滤波器', '平坦区sigma', '纹理能量', 'sigma降幅');
printf('%-24s %10s %12s %12s\n', '', '', '', '%');

base_sigma = [];
results = zeros(numel(filters), 2);
for i = 1:numel(filters)
  I = filters{i};
  % 平坦区：整块标准差（平坦区无结构，标准差即噪声）
  s_flat = std(I(flat_mask));
  % 纹理区：梯度幅值
  [gx, gy] = p02_grad2(I);
  e_tex = mean(sqrt(gx(tex_mask).^2 + gy(tex_mask).^2));
  if i == 1, base_sigma = s_flat; end
  drop = (1 - s_flat/base_sigma)*100;
  results(i, :) = [s_flat, e_tex];
  printf('%-24s %10.3f %12.4f %11.1f%%\n', fnames{i}, s_flat, e_tex, drop);
end

%% ---- 2.4 强度扫描：构造 sigma-细节 双曲线 ----
printf('\n--- 2.4 降噪强度扫描（高斯核，sigma_s 变化）---\n');
ks_list = [3 5 7 9 11];
sig_list = [0.8 1.2 1.8 2.4 3.0];
scan_sigma = [];
scan_tex = [];
printf('%-10s %-12s %12s %12s\n', '核尺寸', '核sigma', '平坦区sigma', '纹理能量');
for a = 1:numel(ks_list)
  for b = 1:numel(sig_list)
    kk = p02_gauss_kernel(ks_list(a), sig_list(b));
    ff = conv2(img_noisy, kk, 'same');
    s1 = std(ff(flat_mask));
    [gx, gy] = p02_grad2(ff);
    e1 = mean(sqrt(gx(tex_mask).^2 + gy(tex_mask).^2));
    scan_sigma(end+1, 1) = s1; %#ok<AGROW>
    scan_tex(end+1, 1)   = e1; %#ok<AGROW>
    printf('%-10d %-12.1f %12.3f %12.4f\n', ks_list(a), sig_list(b), s1, e1);
  end
end

% 归一化后求“双曲线”拟合：sigma * tex = const ?
sn = scan_sigma / max(scan_sigma);
tn = scan_tex   / max(scan_tex);
prod_st = sn .* tn;
printf('\n归一化乘积 sigma*tex 均值 = %.4f，标准差 = %.4f\n', ...
       mean(prod_st), std(prod_st));
printf('乘积近似恒定说明：降噪与细节保留存在守恒式权衡关系。\n');

%% ---- 2.5 时域（3D）降噪与运动拖影 ----
printf('\n--- 2.5 时域帧间平均与运动拖影 ---\n');
NF = 30; HH = 64; WW = 64;
frames = zeros(HH, WW, NF);
true_frames = zeros(HH, WW, NF);
for f = 1:NF
  bg = 100*ones(HH, WW);
  % 一个 20x20 方块，每帧右移 1 像素
  x0 = 10 + (f-1);
  bg(20:39, x0:x0+19) = 200;
  true_frames(:, :, f) = bg;
  frames(:, :, f) = bg + 5*randn(HH, WW);
end

% 帧间平均（模拟 3D 降噪，窗口 1/3/5）
for win = [1 3 5]
  avg = zeros(HH, WW, NF);
  for f = 1:NF
    lo = max(1, f-floor(win/2));
    hi = min(NF, f+floor(win/2));
    avg(:, :, f) = mean(frames(:, :, lo:hi), 3);
  end
  % 静态区残差 vs 运动区残差
  f_mid = round(NF/2);
  err = abs(avg(:,:,f_mid) - true_frames(:,:,f_mid));
  % 静态区：远离方块
  stat_mask = true(HH, WW);
  x0 = 10 + (f_mid-1);
  stat_mask(max(1,20-3):min(HH,39+3), max(1,x0-3):min(WW,x0+22)) = false;
  mov_mask = ~stat_mask;
  printf('窗口 %d 帧：静态区残差 %.3f，运动区残差 %.3f（运动区越大说明拖影越重）\n', ...
         win, mean(err(stat_mask)), mean(err(mov_mask)));
end

%% ---- 2.6 绘图 ----
figure('visible', 'off');
subplot(2,3,1); imagesc(img_noisy); colormap(gray); axis image; axis off;
title('含噪原图');
for i = 2:numel(filters)
  subplot(2,3,i); imagesc(filters{i}); colormap(gray); axis image; axis off;
  title(fnames{i});
end
subplot(2,3,6);
plot(results(:,1), results(:,2), 'o-', 'linewidth', 1.3, 'markersize', 7);
grid on; xlabel('平坦区噪声 sigma'); ylabel('纹理区细节能量');
title('降噪-细节权衡曲线');
for i = 1:size(results,1)
  text(results(i,1), results(i,2), ['  ' fnames{i}], 'fontsize', 7);
end

try
  print(gcf, fullfile(outdir, 'exp02_denoise.png'), '-dpng', '-r120');
  printf('\n图已保存: %s\n\n', fullfile(outdir, 'exp02_denoise.png'));
catch err
  printf('\n绘图保存失败: %s\n\n', err.message);
end

printf('实验 2 完成。\n');
printf('硬件侧待补：用 ISP 调试工具逐档调节降噪强度，采集同结构数据与本节曲线对比。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p02_border_mask.m、p02_gauss_kernel.m、p02_grad2.m、p02_bilateral.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
