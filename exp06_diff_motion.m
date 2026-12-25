% exp06_diff_motion.m
% 第 6 章实验：一阶差分方程与 AOV 运动检测
% 运行：octave exp06_diff_motion.m
% 依赖：无
%
% 核心：运动检测的数学本质是 H(z) = 1 - z^-1 的高通滤波
%       直流（静止背景）增益为 0，变化（运动）被保留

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
printf('实验 6：差分方程与运动检测\n');
printf('==================================================\n\n');

%% ---- 6.1 H(z) = 1 - z^-1 的幅频特性 ----
printf('--- 6.1 一阶差分器的频响 ---\n');
w = linspace(0, pi, 512);
H = 1 - exp(-1j*w);
mag_num = abs(H);
mag_ana = 2*abs(sin(w/2));      % 解析式 |H| = 2|sin(w/2)|

printf('最大偏差 (数值 vs 解析) = %.3e\n', max(abs(mag_num - mag_ana)));
printf('%-14s %-14s %-14s\n', '频率(rad)', '|H|', '说明');
printf('%-14.2f %-14.4f %-14s\n', 0, mag_ana(1), '直流完全抑制');
printf('%-14.2f %-14.4f %-14s\n', pi/4, interp1(w, mag_ana, pi/4), '低频弱');
printf('%-14.2f %-14.4f %-14s\n', pi/2, interp1(w, mag_ana, pi/2), '中频');
printf('%-14.2f %-14.4f %-14s\n', pi, mag_ana(end), 'Nyquist 增益最大');
printf('\n物理含义：完全静止的画面差分输出为 0（不触发 AOV 唤醒）；\n');
printf('          运动产生的帧间变化被放大，可作为检测依据。\n\n');

%% ---- 6.2 差分器的时域问题：孔径效应 ----
printf('--- 6.2 孔径效应（慢速运动检测不到）---\n');
Nf = 60; Ts = 1/25;
n = (0:Nf-1)';
printf('%-16s %-18s %-18s\n', '运动速度(px/帧)', '峰值差分', '是否可检出(>阈值8)');
for v = [0.05 0.2 0.5 1 2 5]
  % 一个亮度为 60 的亮点匀速移动，背景 0
  pos = v*n;
  % 用高斯光斑模拟目标
  sig_blob = 2.5;
  framevals = zeros(Nf, 1);
  xaxis = -5:0.1:400;      % 覆盖最快 5px/帧 x 60 帧的位移范围
  prev = [];
  peak_d = 0;
  for f = 1:Nf
    prof = 60*exp(-((xaxis - (5+pos(f))).^2)/(2*sig_blob^2));
    if ~isempty(prev)
      peak_d = max(peak_d, max(abs(prof - prev)));
    end
    prev = prof;
  end
  if peak_d > 8, ok = '是'; else, ok = '否(漏检)'; end
  printf('%-16.2f %-18.3f %-18s\n', v, peak_d, ok);
end
printf('\n判读：速度超过光斑半径后差分饱和，速度过慢时差分输出低于噪声门限。\n');
printf('      实际 AOV 会配合多帧累积与 nr3d MD 改善这一问题。\n\n');

%% ---- 6.3 合成视频序列：背景噪声 + 运动目标 ----
H = 128; W = 128; NF = 40;
randn('state', 99);

frames = zeros(H, W, NF);
gt_mask = false(H, W, NF);
BLOB = 24;

for f = 1:NF
  bg = 110 + 3.5*randn(H, W);
  x0 = 8 + round(2.0*(f-1));      % 每帧右移 2 像素
  y0 = 40 + round(4*sin(2*pi*(f-1)/NF));  % 同时上下摆动
  x1 = min(W, x0+BLOB-1);
  y1 = min(H, y0+BLOB-1);
  bg(y0:y1, x0:x1) = 190;
  frames(:, :, f) = bg;
  m = false(H, W);
  m(y0:y1, x0:x1) = true;
  gt_mask(:, :, f) = m;
end

%% ---- 6.4 帧差检测与 ROC ----
printf('--- 6.4 帧差运动检测的阈值扫描 ---\n');
thr_list = [2 4 6 8 10 12 14 16 20 25 30];
PD = zeros(size(thr_list));
PFA = zeros(size(thr_list));

% 统计所有帧对
for ti = 1:numel(thr_list)
  thr = thr_list(ti);
  tp = 0; fp = 0; np = 0; nn_ = 0;
  for f = 2:NF
    d = abs(frames(:,:,f) - frames(:,:,f-1));
    det = d > thr;
    gt = gt_mask(:,:,f) | gt_mask(:,:,f-1);
    % 排除边界
    valid = p06_border_mask(H, W, 2);
    tp  = tp  + sum(sum(det & gt & valid));
    np  = np  + sum(sum(gt & valid));
    fp  = fp  + sum(sum(det & ~gt & valid));
    nn_ = nn_ + sum(sum(~gt & valid));
  end
  PD(ti)  = tp/np*100;
  PFA(ti) = fp/nn_*100;
end

printf('%-10s %-14s %-14s\n', '阈值', '检测率(%)', '虚警率(%)');
for ti = 1:numel(thr_list)
  printf('%-10d %-14.2f %-14.4f\n', thr_list(ti), PD(ti), PFA(ti));
end

% 找最佳工作点：在虚警率 < 0.5% 下检测率最高
ok = find(PFA < 0.5);
if ~isempty(ok)
  [~, kbest] = max(PD(ok));
  ibest = ok(kbest);
  printf('\n推荐工作点：阈值 = %d，检测率 = %.2f%%，虚警率 = %.4f%%\n\n', ...
         thr_list(ibest), PD(ibest), PFA(ibest));
end

%% ---- 6.5 三点差分 vs 两点差分 ----
printf('--- 6.5 差分器阶数的影响 ---\n');
printf('%-22s %-16s %-16s\n', '差分方式', '检测率(%)', '虚警率(%)');
thr_fix = 10;

% 两点差分
tp = 0; fp = 0; np = 0; nn_ = 0;
for f = 2:NF
  d = abs(frames(:,:,f) - frames(:,:,f-1));
  det = d > thr_fix;
  gt = gt_mask(:,:,f) | gt_mask(:,:,f-1);
  valid = p06_border_mask(H, W, 2);
  tp  = tp + sum(sum(det & gt & valid));
  np  = np + sum(sum(gt & valid));
  fp  = fp + sum(sum(det & ~gt & valid));
  nn_ = nn_ + sum(sum(~gt & valid));
end
printf('%-22s %-16.2f %-16.4f\n', 'y(n)-y(n-1)', tp/np*100, fp/nn_*100);

% 三点差分：y(n) - y(n-2) 等效中心差分，对匀速运动更敏感
tp = 0; fp = 0; np = 0; nn_ = 0;
for f = 3:NF
  d = abs(frames(:,:,f) - frames(:,:,f-2))/2;
  det = d > thr_fix/2;
  gt = gt_mask(:,:,f) | gt_mask(:,:,f-2);
  valid = p06_border_mask(H, W, 2);
  tp  = tp + sum(sum(det & gt & valid));
  np  = np + sum(sum(gt & valid));
  fp  = fp + sum(sum(det & ~gt & valid));
  nn_ = nn_ + sum(sum(~gt & valid));
end
printf('%-22s %-16.2f %-16.4f\n', '[y(n)-y(n-2)]/2', tp/np*100, fp/nn_*100);

% 背景建模：与静态背景均值比较
bg_est = mean(frames(:,:,1:5), 3);
tp = 0; fp = 0; np = 0; nn_ = 0;
for f = 6:NF
  d = abs(frames(:,:,f) - bg_est);
  det = d > thr_fix;
  gt = gt_mask(:,:,f);
  valid = p06_border_mask(H, W, 2);
  tp  = tp + sum(sum(det & gt & valid));
  np  = np + sum(sum(gt & valid));
  fp  = fp + sum(sum(det & ~gt & valid));
  nn_ = nn_ + sum(sum(~gt & valid));
end
printf('%-22s %-16.2f %-16.4f\n', '背景减除法', tp/np*100, fp/nn_*100);
printf('\n判读：背景减除对静止相机更优，但 AOV 场景背景会漂移（光照、云影），\n');
printf('      因此芯片实际采用 nr3d MD 的自适应背景估计。\n\n');

%% ---- 6.6 AOV 唤醒水线仿真 ----
printf('--- 6.6 检测结果转为 AOV 唤醒决策 ---\n');
% 场景：前 20 帧静止，20-40 帧有运动
scene = [zeros(20,1); ones(20,1)];
% MD 输出为触发像素数
md_out = [2*ones(20,1); 180+30*randn(20,1)];
waterline = 100;
wake = md_out > waterline;

printf('%-12s %-14s %-14s %-12s\n', '帧号', 'MD像素数', '是否唤醒', '真值');
for f = [1 15 20 22 25 40]
  if wake(f), s = '唤醒(dump)'; else, s = '睡下'; end
  if scene(f) > 0, gt = '有运动'; else, gt = '静止'; end
  printf('%-12d %-14.1f %-14s %-12s\n', f, md_out(f), s, gt);
end
printf('\n唤醒后的动作序列：唤醒 -> 截图 -> MD&人形检测 -> 睡下\n');
printf('若 nn 二次确认为人形，则上报事件；否则仅本地丢弃，避免误唤醒耗电。\n\n');

%% ---- 6.7 绘图 ----
figure('visible', 'off');
subplot(2,3,1);
plot(w, mag_num, 'b-', 'linewidth', 1.5); hold on;
plot(w, mag_ana, 'r--', 'linewidth', 1.2); hold off;
grid on; xlabel('归一化频率 (rad/sample)'); ylabel('|H|');
title('一阶差分器幅频响应 |H|=2|sin(w/2)|');
legend('数值', '解析', 'location', 'northwest');

subplot(2,3,2);
imagesc(frames(:,:,1)); colormap(gray); axis image; axis off; title('第 1 帧');

subplot(2,3,3);
imagesc(frames(:,:,20)); colormap(gray); axis image; axis off; title('第 20 帧');

subplot(2,3,4);
imagesc(abs(frames(:,:,20)-frames(:,:,19))); colormap(gray); axis image; axis off;
title('帧间差分');

subplot(2,3,5);
imagesc(abs(frames(:,:,20)-frames(:,:,19)) > 10); colormap(gray); axis image; axis off;
title('二值化检测结果 (thr=10)');

subplot(2,3,6);
plot(PFA, PD, 'ko-', 'linewidth', 1.3, 'markerfacecolor', 'k');
grid on; xlabel('虚警率 (%)'); ylabel('检测率 (%)');
title('帧差检测 ROC 曲线');

try
  print(gcf, fullfile(outdir, 'exp06_motion.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp06_motion.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 6 完成。\n');
printf('硬件侧做法（本手册第一章已给出完整命令链）：\n');
printf('  make appconfig -> Video Group 0 -> VPU Config -> Channel 2 -> NN ENABLE\n');
printf('  ./gznbg.sh 1 case30083_persondet.nbg\n');
printf('  tftp 40000000 nbg.img; sf erase 700000 400000; sf write 40000000 700000 400000\n');
printf('  nna_init(0, &det_hdl, PERSON_DET, det_model, 640, 640);\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p06_border_mask.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
