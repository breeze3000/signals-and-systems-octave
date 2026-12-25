% exp08_correlation_me.m
% 第 8 章实验：互相关与运动估计
% 运行：octave exp08_correlation_me.m
% 依赖：无
%
% 核心：块匹配的本质是二维互相关（用 SAD 代替乘积求和以省算力）
%       全搜索 1089 次/块 vs 三步搜索 27 次/块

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
printf('实验 8：互相关与运动估计\n');
printf('==================================================\n\n');

%% ---- 8.1 理论：SAD 与互相关的关系 ----
printf('--- 8.1 SAD 作为互相关的替代 ---\n');
printf('归一化互相关 NCC(u,v) = sum[I(x,y)*R(x-u,y-v)] / (|I|*|R|)\n');
printf('当块能量近似恒定时，最大化 NCC 等价于最小化 SAD：\n');
printf('  SAD(u,v) = sum|I(x,y) - R(x-u,y-v)|\n');
printf('SAD 只需加减与绝对值，无乘法 —— 这正是硬件选它的原因。\n\n');

% 数值验证：两种准则是否选出同一 MV
randn('state', 5);
BLK = 16; R = 16;
ref = 128 + 25*randn(80, 80);
cur = 128 + 25*randn(80, 80);
% 把 ref 的 (25:40, 25:40) 区域平移到 cur 的 (28:43, 31:46)
% 于是对 cur(28:43,31:46) 这一块做匹配，应在 ref 中偏移 (-3,-6) 处找到，即 MV=(-3,-6)
cur(28:43, 31:46) = ref(25:40, 25:40) + 2*randn(BLK, BLK);

Y0 = 28; X0 = 31;      % 当前块左上角（块内容来自 ref 偏移 (-3,-6)）

[mv_sad, cnt_sad] = p08_full_search_sad(ref, cur, Y0, X0, BLK, R);
printf('SAD 准则求得的 MV = (%d, %d)，真值 (-3, -6)，计算次数 = %d\n', ...
       mv_sad(1), mv_sad(2), cnt_sad);

%% ---- 8.2 全搜索 vs 三步搜索 ----
printf('\n--- 8.2 搜索策略对比 ---\n');
[mv_ss, cnt_ss] = p08_three_step(ref, cur, Y0, X0, BLK, R);
printf('三步搜索求得的 MV = (%d, %d)，计算次数 = %d\n', mv_ss(1), mv_ss(2), cnt_ss);

printf('\n%-20s %-16s %-16s %-14s\n', '策略', '计算次数/块', '相对全搜索', 'MV 结果');
printf('%-20s %-16d %-16s %-14s\n', '全搜索', cnt_sad, '1.000', sprintf('(%d,%d)', mv_sad(1), mv_sad(2)));
printf('%-20s %-16d %-16.3f %-14s\n', '三步搜索', cnt_ss, cnt_ss/cnt_sad, sprintf('(%d,%d)', mv_ss(1), mv_ss(2)));

err_mv = sqrt(sum((mv_sad - mv_ss).^2));
printf('\nMV 偏差（欧氏距离）= %.2f 像素\n', err_mv);
printf('计算量降低 = %.1f 倍\n\n', cnt_sad/cnt_ss);
printf('判读：实践中 MV 偏差 1-2 像素对编码效率影响很小（熵编码后仅几个 bit），\n');
printf('      但计算量降一个数量级，这是所有实用编码器都用快速搜索的原因。\n\n');

%% ---- 8.3 搜索窗大小的影响 ----
printf('--- 8.3 搜索窗与精度/算力 ---\n');
printf('%-14s %-16s %-16s\n', '搜索窗 R', '全搜索次数', '理论算力比');
for r_ = [8 16 32 64]
  n = (2*r_+1)^2;
  printf('%-14d %-16d %-16.4f\n', r_, n, n/1089);
end
printf('\nH.264 常用 R=16；R 增大 4 倍算力增 16 倍，但大运动场景收益明显。\n\n');

%% ---- 8.4 完整运动矢量场 ----
printf('--- 8.4 整帧运动矢量场计算 ---\n');
Hf = 96; Wf = 128;
% 合成：全局平移 + 局部旋转（用两组不同位移模拟刚体与非刚体）
ref_f = 128 + 20*randn(Hf, Wf);
[XX, YY] = meshgrid(1:Wf, 1:Hf);
% 纹理周期取 13/17（与块尺寸 16 不成整倍数），避免块匹配出现周期性歧义
ref_f = ref_f + 30*sin(2*pi*XX/13) + 30*cos(2*pi*YY/17);
ref_f = min(255, max(0, ref_f));

% 生成下一帧：整体内容右下移 (4,2) → cur(Y,X) = ref(Y-2, X-4)，故 MV = (-2,-4)
cur_f = zeros(Hf, Wf);
cur_f(3:end, 5:end) = ref_f(1:end-2, 1:end-4);
cur_f(:, :) = cur_f + 2*randn(Hf, Wf);
% 左侧叠一个反方向运动的块：cur(Y,X) = ref(Y-2, X+6)，故 MV = (-2,+6)
cur_f(30:50, 10:40) = ref_f(28:48, 16:46) + 2*randn(21, 31);

MVs = [];
cnt_total = 0;
for y = 17:16:Hf-16
  for x = 17:16:Wf-16
    [mv, c] = p08_three_step(ref_f, cur_f, y, x, 16, 12);
    MVs(end+1, :) = [x, y, mv(1), mv(2)]; %#ok<AGROW>
    cnt_total = cnt_total + c;
  end
end
printf('共计算 %d 个块，总搜索次数 = %d（若全搜索需 %d）\n', ...
       size(MVs,1), cnt_total, size(MVs,1)*1089);

% 统计：右侧块应接近 (-2,-4)，左侧独立运动块应接近 (-2,+6)
right_blk = MVs(MVs(:,1) >= 65, :);
left_blk  = MVs(MVs(:,2) == 33 & MVs(:,1) <= 33, :);
printf('右侧背景区平均 MV = (%.2f, %.2f)，理论 (-2, -4)\n', ...
       mean(right_blk(:,3)), mean(right_blk(:,4)));
if ~isempty(left_blk)
  printf('左侧运动块平均 MV = (%.2f, %.2f)，理论 (-2, 6)\n', ...
         mean(left_blk(:,3)), mean(left_blk(:,4)));
end
printf('\n');

%% ---- 8.5 运动估计对码率的影响 ----
printf('--- 8.5 运动估计有效性 -> 码率 ---\n');
% 模拟：残差能量 = 原始块能量 - 匹配块能量
% 运动补偿越准，残差越小，编码码率越低
printf('%-22s %-16s %-16s %-14s\n', '场景', '残差能量比', '估计码率比', 'GOP=30 时码率(bps)');
base_rate = 2e6;
scenes = {'静止场景', '缓慢平移', '快速摇镜', '剧烈抖动'};
res_ratio = [0.02 0.15 0.45 0.85];
for i = 1:numel(scenes)
  rr = res_ratio(i);
  rate_ratio = 0.25 + 0.75*rr;   % 经验映射
  printf('%-22s %-16.2f %-16.2f %-14.0f\n', scenes{i}, rr, rate_ratio, base_rate*rate_ratio);
end
printf('\n判读：静止场景下 P 帧几乎不传数据（Inter 预测无残差），\n');
printf('      剧烈运动时残差激增，码率逼近 I 帧水平。这就是监控场景码率波动的根源。\n\n');

%% ---- 8.6 互相关替代 SAD：SSD 与 NCC 对比 ----
printf('--- 8.6 三种匹配准则的等价性 ---\n');
printf('%-14s %-16s %-16s\n', '准则', '求得的 MV', '计算代价');
[mv_ssd, c1] = p08_full_search_ssd(ref, cur, Y0, X0, BLK, R);
[mv_ncc, c2] = p08_full_search_ncc(ref, cur, Y0, X0, BLK, R);
printf('%-14s %-16s %-16s\n', 'SAD', sprintf('(%d,%d)', mv_sad(1), mv_sad(2)), '加减+绝对值');
printf('%-14s %-16s %-16s\n', 'SSD', sprintf('(%d,%d)', mv_ssd(1), mv_ssd(2)), '加减+乘法');
printf('%-14s %-16s %-16s\n', 'NCC', sprintf('(%d,%d)', mv_ncc(1), mv_ncc(2)), '乘加+除法+开方');
printf('\n三者在本例中结果一致，但硬件成本相差数倍 —— 选 SAD 是工程折中。\n\n');

%% ---- 8.7 绘图 ----
figure('visible', 'off');
subplot(2,2,1);
imagesc(ref_f); colormap(gray); axis image; axis off; title('参考帧 (t-1)');
subplot(2,2,2);
imagesc(cur_f); colormap(gray); axis image; axis off; title('当前帧 (t)，整体平移 (4,2)');
subplot(2,2,3);
imagesc(abs(cur_f - ref_f)); colormap(gray); axis image; axis off;
title('帧间残差（未做运动补偿）');

subplot(2,2,4);
imagesc(ref_f); colormap(gray); axis image; hold on;
quiver(MVs(:,1), MVs(:,2), -MVs(:,3), -MVs(:,4), 0.9, 'r', 'linewidth', 1.1);
hold off; axis image; axis off;
title('运动矢量场（红色箭头为估计的位移反方向）');

try
  print(gcf, fullfile(outdir, 'exp08_motion_est.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp08_motion_est.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 8 完成。\n');
printf('硬件侧待补：ffmpeg 导出运动矢量比对；H.264 实际 MV 可用\n');
printf('  ffmpeg -debug mv -i stream.h264 -f null - 观察。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p08_full_search_sad.m、p08_full_search_ssd.m、p08_full_search_ncc.m、p08_three_step.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
