% exp04_dct_energy.m
% 第 4 章实验：正交变换的能量集中特性与编码量化
% 运行：octave exp04_dct_energy.m
% 依赖：无（DCT 矩阵本地构造，不依赖 signal/image 包）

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
printf('实验 4：正交变换与能量集中\n');
printf('==================================================\n\n');

%% ---- 4.1 构造 8x8 DCT-II 矩阵 ----
N = 8;
C = p04_dct_matrix(N);

% 正交性验证：C*C' 应为单位阵
err_orth = max(max(abs(C*C' - eye(N))));
printf('--- 4.1 DCT 矩阵正交性 ---\n');
printf('max|C*C''-I| = %.3e  （应接近机器精度）\n\n', err_orth);

%% ---- 4.2 四种典型块的 DCT 能量分布 ----
% (a) 平坦块  (b) 水平条纹  (c) 垂直边缘  (d) 强纹理
blk_flat  = 128*ones(N, N);
blk_hstr  = repmat(128 + 30*sin(2*pi*(1:N)/4), N, 1);
blk_edge  = [128*ones(N,4), 190*ones(N,4)];
blk_tex   = 128 + 40*randn(N, N);

blocks = {blk_flat, blk_hstr, blk_edge, blk_tex};
bnames = {'平坦块', '水平条纹', '垂直边缘', '随机纹理'};

printf('--- 4.2 各类型块的能量集中度 ---\n');
printf('%-12s %12s %12s %12s\n', '块类型', '总能量', '左上2x2占比', '左上1x1占比');

res_ratio = zeros(4, 2);
for i = 1:numel(blocks)
  D = C * blocks{i} * C';          % 二维 DCT
  E = D.^2;
  tot = sum(E(:));
  r22 = sum(sum(E(1:2, 1:2)))/tot*100;
  r11 = E(1,1)/tot*100;
  res_ratio(i, :) = [r11, r22];
  printf('%-12s %12.0f %11.1f%% %11.1f%%\n', bnames{i}, tot, r22, r11);
end
printf('\n判读：平坦块 DC 一项即占绝大部分能量，几乎不需编码 AC 系数；\n');
printf('      纹理块能量向高频扩散，需编码更多系数 —— 这正是码率随场景变化的原因。\n\n');

%% ---- 4.3 反变换验证 ----
printf('--- 4.3 正反变换可逆性 ---\n');
D = C * blk_hstr * C';
rec = C' * D * C;
printf('重构最大误差 = %.3e\n\n', max(abs(rec(:) - blk_hstr(:))));

%% ---- 4.4 JPEG 标准量化表与 QP 扫描 ----
Q50 = [16 11 10 16 24 40 51 61;
       12 12 14 19 26 58 60 55;
       14 13 16 24 40 57 69 56;
       14 17 22 29 51 87 80 62;
       18 22 37 56 68 109 103 77;
       24 35 55 64 81 104 113 92;
       49 64 78 87 103 121 120 101;
       72 92 95 98 112 100 103 99];

% 构造一幅 128x128 测试图：含平坦区与纹理区
H = 128; W = 128;
img = zeros(H, W);
img(:, 1:64) = 128 + 6*randn(H, 64);                     % 平坦
[xx, yy] = meshgrid(1:64, 1:H);
img(:, 65:128) = 128 + 35*sin(2*pi*xx/5) + 25*cos(2*pi*yy/7);  % 纹理
img = round(min(255, max(0, img)));
img = img - 128;   % level shift

printf('--- 4.4 QP 扫描：量化强度 vs 码率 vs PSNR ---\n');
printf('%-8s %-14s %-14s %-14s\n', 'QP', '缩放因子', '非零系数占比', 'PSNR(dB)');

qp_list = [20 26 32 38 44];
rows = [];
for qi = 1:numel(qp_list)
  qp = qp_list(qi);
  scale = p04_jpeg_scale(qp);
  Q = max(1, round(Q50*scale));

  nz = 0; total = 0;
  rec_img = zeros(H, W);
  for by = 1:8:H
    for bx = 1:8:W
      blk = img(by:by+7, bx:bx+7);
      D = C * blk * C';
      Dq = round(D ./ Q);
      nz = nz + sum(Dq(:) ~= 0);
      total = total + 64;
      rec_img(by:by+7, bx:bx+7) = C' * (Dq .* Q) * C;
    end
  end
  mse = mean((rec_img(:) - img(:)).^2);
  psnr = 10*log10(255^2/mse);
  nzr = nz/total*100;
  rows(end+1, :) = [qp, scale, nzr, psnr]; %#ok<AGROW>
  printf('%-8d %-14.3f %13.1f%% %14.2f\n', qp, scale, nzr, psnr);
end

%% ---- 4.5 验证 QP+6 码率减半 ----
printf('\n--- 4.5 QP+6 规则验证 ---\n');
printf('%-8s %-16s %-16s\n', 'QP对比', '码率比(非零系数)', 'PSNR差(dB)');
for qi = 1:numel(qp_list)-1
  ratio = rows(qi+1,3)/rows(qi,3);
  dpsnr = rows(qi+1,4) - rows(qi,4);
  printf('%d->%d   %-16.3f %-16.2f\n', qp_list(qi), qp_list(qi+1), ratio, dpsnr);
end
printf('\n理论：QP 每增加 6，DCT 量化步长翻倍，码率约减半（比值 ~0.5）。\n');
printf('实测比值受非零系数统计方式与舍入影响，通常落在 0.4-0.6。\n\n');

%% ---- 4.6 低频能量随频率的累积分布 ----
D0 = C * img(1:8, 1:8) * C';
E0 = D0.^2;
cum = zeros(1, 15);
for k = 1:15
  s = 0;
  for u = 0:7
    v = k-1-u;
    if v >= 0 && v <= 7
      s = s + E0(u+1, v+1);
    end
  end
  cum(k) = s/sum(E0(:))*100;
end
cumsum_c = cumsum(cum);

%% ---- 4.7 绘图 ----
figure('visible', 'off');
subplot(2,3,1); imagesc(img); colormap(gray); axis image; axis off;
title('原始测试图');
for i = 1:4
  subplot(2,3,i+1);
  D = C * blocks{i} * C';
  imagesc(log(abs(D)+1)); colormap(gray); axis image; axis off;
  title(['DCT 系数(log): ' bnames{i}]);
end

subplot(2,3,6);
[ax, h1, h2] = plotyy(rows(:,1), rows(:,3), rows(:,1), rows(:,4));
grid on;
set(get(ax(1), 'ylabel'), 'string', '非零系数占比 (%)');
set(get(ax(2), 'ylabel'), 'string', 'PSNR (dB)');
xlabel('QP');
title('QP-码率-PSNR 关系');

try
  print(gcf, fullfile(outdir, 'exp04_dct.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp04_dct.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 4 完成。\n');
printf('硬件侧待补：改用板端实际码流，用 ffmpeg -debug dctcoef 导出系数分布核对。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p04_dct_matrix.m、p04_jpeg_scale.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
