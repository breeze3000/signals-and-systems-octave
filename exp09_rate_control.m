% exp09_rate_control.m
% 第 9 章实验：反馈控制与码率控制
% 运行：octave exp09_rate_control.m
% 依赖：无
%
% 核心：CBR 码率控制是一个负反馈闭环
%       缓冲占用上升 -> QP 上升 -> 码率下降 -> 缓冲回落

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
printf('实验 9：反馈控制与码率控制\n');
printf('==================================================\n\n');

%% ---- 9.1 系统建模 ----
printf('--- 9.1 码率控制系统模型 ---\n');
FPS = 25;
TARGET_BPS = 2.0e6;
BUDGET = TARGET_BPS/FPS;          % 每帧比特预算 = 80000 bit
DURATION = 300;                    % 仿真 5 分钟
NF = FPS*DURATION;

% 缓冲模型：单位比特
BUF_MAX = 8*BUDGET;                % 编码缓冲上限 8 帧预算
BUF_INIT = BUF_MAX/2;

printf('目标码率 %.2f Mbps，帧率 %d fps，每帧预算 %.0f bit\n', ...
       TARGET_BPS/1e6, FPS, BUDGET);
printf('缓冲上限 = %.0f bit（%.1f 帧预算）\n\n', BUF_MAX, BUF_MAX/BUDGET);

%% ---- 9.2 场景复杂度构造 ----
% 复杂度 s(t)：静止 0.3，正常 1.0，扰动期 3.0
s_complex = ones(NF, 1);
s_complex(1:100*FPS) = 0.3;                              % 前 100 秒静止
s_complex(100*FPS+1:150*FPS) = 1.0;                      % 正常
s_complex(150*FPS+1:190*FPS) = 3.0;                      % 150s 处扰动：大量运动
s_complex(190*FPS+1:end) = 1.0;                          % 恢复

% 叠加随机波动
randn('state', 33);
s_complex = max(0.05, s_complex .* (1 + 0.15*randn(NF, 1)));

%% ---- 9.3 CBR 比例控制 ----
printf('--- 9.3 CBR 闭环控制 ---\n');
% 码率模型：r = K * s * 2^(-(QP-26)/6)
K_RATE = BUDGET/1.0;    % 使 QP=26, s=1 时恰好命中预算

QP = 26*ones(NF, 1);
BUF = zeros(NF, 1);
RATE = zeros(NF, 1);
BUF(1) = BUF_INIT;

KP = 6.0;               % 比例增益
KI = 0.02;              % 积分增益
integ = 0;

for t = 2:NF
  % 控制器：缓冲占用误差归一化
  err = (BUF(t-1) - BUF_MAX/2)/BUF_MAX;     % -0.5 ~ +0.5
  integ = integ + err;
  integ = max(-5, min(5, integ));
  dqp = KP*err + KI*integ;

  QP(t) = round(26 + dqp);
  % 限制每帧 QP 变化幅度，避免画面闪烁
  QP(t) = max(QP(t-1)-2, min(QP(t-1)+2, QP(t)));
  QP(t) = max(10, min(51, QP(t)));

  % 该帧实际产生的比特
  r = K_RATE * s_complex(t) * 2^(-(QP(t)-26)/6);
  r = max(500, r);
  RATE(t) = r;

  % 缓冲更新
  BUF(t) = BUF(t-1) + (r - BUDGET);
  BUF(t) = max(0, min(BUF_MAX*1.2, BUF(t)));
end

avg_rate_cbr = mean(RATE)*FPS;
std_rate_cbr = std(RATE)*FPS;
printf('CBR：平均码率 %.3f Mbps，标准差 %.3f Mbps，缓冲峰值 %.1f%%\n', ...
       avg_rate_cbr/1e6, std_rate_cbr/1e6, max(BUF)/BUF_MAX*100);

%% ---- 9.4 VBR 固定 QP 对照 ----
printf('\n--- 9.4 VBR（固定 QP=26）对照 ---\n');
QP_VBR = 26;
RATE_VBR = K_RATE * s_complex * 2^(-(QP_VBR-26)/6);
RATE_VBR = max(500, RATE_VBR);
avg_rate_vbr = mean(RATE_VBR)*FPS;
std_rate_vbr = std(RATE_VBR)*FPS;
printf('VBR：平均码率 %.3f Mbps，标准差 %.3f Mbps\n', ...
       avg_rate_vbr/1e6, std_rate_vbr/1e6);

printf('\n%-14s %-16s %-16s\n', '模式', '平均码率', '码率波动(标准差)');
printf('%-14s %-16s %-16s\n', 'CBR', sprintf('%.3f Mbps', avg_rate_cbr/1e6), ...
       sprintf('%.3f Mbps', std_rate_cbr/1e6));
printf('%-14s %-16s %-16s\n', 'VBR', sprintf('%.3f Mbps', avg_rate_vbr/1e6), ...
       sprintf('%.3f Mbps', std_rate_vbr/1e6));
printf('\n判读：CBR 的码率标准差远小于 VBR —— 带宽受限的直播场景必须选 CBR。\n');
printf('      VBR 在静止期省下的带宽可用于运动期画质，适合本地存储。\n\n');

%% ---- 9.5 扰动响应分析 ----
printf('--- 9.5 扰动响应：150 秒处场景复杂度突增 3 倍 ---\n');
t_dist = 150*FPS;
seg = t_dist:min(NF, t_dist+8*FPS);
printf('%-12s %-14s %-14s %-14s\n', '时刻(s)', '场景复杂度', 'QP', '缓冲占用(%)');
for t = seg(1:10:end)'
  printf('%-12.1f %-14.2f %-14d %-14.1f\n', ...
         t/FPS, s_complex(t), QP(t), BUF(t)/BUF_MAX*100);
end

% 恢复时间：QP 回到 26±1 且缓冲回到 40%-60%
rec_t = NaN;
for t = t_dist:NF
  if abs(QP(t)-26) <= 1 && BUF(t)/BUF_MAX < 0.6 && BUF(t)/BUF_MAX > 0.4
    rec_t = (t - t_dist)/FPS;
    break;
  end
end
if ~isnan(rec_t)
  printf('\n扰动恢复时间 = %.2f 秒（QP 回到 26±1 且缓冲回到 40-60%%）\n\n', rec_t);
else
  printf('\n仿真时长内未完全恢复，说明增益偏小或扰动过强。\n\n');
end

%% ---- 9.6 控制器增益对稳定性的影响 ---
printf('--- 9.6 控制器增益扫描 ---\n');
printf('%-10s %-16s %-16s %-16s\n', 'KP', '码率标准差', '缓冲峰值', '恢复时间(s)');
for kp = [0.5 2 6 12 25]
  [Q_, B_, R_] = p09_run_cbr(s_complex, K_RATE, BUDGET, BUF_MAX, BUF_INIT, kp, 0.02);
  % 恢复时间
  rt = NaN;
  for t = t_dist:NF
    if abs(Q_(t)-26) <= 1 && B_(t)/BUF_MAX < 0.6 && B_(t)/BUF_MAX > 0.4
      rt = (t - t_dist)/FPS; break;
    end
  end
  printf('%-10.1f %-16.3f %-16.1f %-16s\n', kp, std(R_)*FPS/1e6, ...
         max(B_)/BUF_MAX*100, num2str(rt, '%.2f'));
end
printf('\n判读：KP 过小响应慢（缓冲持续超限），过大则 QP 剧烈跳动（画质闪烁）。\n');
printf('      实际编码器多采用 PID + 前馈（场景复杂度预估）的组合。\n\n');

%% ---- 9.7 缓冲区溢出现象 ----
printf('--- 9.7 无控制时的缓冲溢出 ---\n');
% 假设固定 QP=26 不做码率控制
B_nc = zeros(NF, 1); B_nc(1) = BUF_INIT;
for t = 2:NF
  B_nc(t) = B_nc(t-1) + (RATE_VBR(t) - BUDGET);
end
printf('固定 QP=26 不控码率：缓冲最终 %.0f bit（上限 %.0f bit）\n', ...
       B_nc(end), BUF_MAX);
if max(B_nc) > BUF_MAX
  over_t = find(B_nc > BUF_MAX, 1);
  printf('第 %.1f 秒开始缓冲溢出 —— 溢出后只能丢帧\n', over_t/FPS);
end
printf('\n');

%% ---- 9.8 绘图 ----
figure('visible', 'off');
tt = (0:NF-1)'/FPS/60;   % 分钟

subplot(3,1,1);
plot(tt, RATE*FPS/1e6, 'b-'); hold on;
plot(tt, RATE_VBR*FPS/1e6, 'r-', 'linewidth', 0.8);
plot(tt, TARGET_BPS/1e6*ones(NF,1), 'k--'); hold off;
grid on; ylabel('码率 (Mbps)'); xlabel('时间 (分钟)');
title('CBR（蓝）与 VBR（红）码率对比');
legend('CBR 实际', 'VBR 实际', '目标码率', 'location', 'northeast');

subplot(3,1,2);
plot(tt, QP, 'm-', 'linewidth', 1.2);
grid on; ylabel('QP'); xlabel('时间 (分钟)');
title('QP 随场景复杂度的自适应调节');
ylim([10 51]);

subplot(3,1,3);
plot(tt, BUF/BUF_MAX*100, 'g-', 'linewidth', 1.2); hold on;
plot(tt, 100*ones(NF,1), 'r--'); hold off;
grid on; ylabel('缓冲占用 (%)'); xlabel('时间 (分钟)');
title('编码缓冲占用：闭环控制在安全区间内');
ylim([0 130]);

try
  print(gcf, fullfile(outdir, 'exp09_rate_control.png'), '-dpng', '-r120');
  printf('图已保存: %s\n\n', fullfile(outdir, 'exp09_rate_control.png'));
catch err
  printf('绘图保存失败: %s\n\n', err.message);
end

printf('实验 9 完成。\n');
printf('硬件侧待补：用板端实际码流按 1 秒窗口统计瞬时码率，与本节曲线形态对比。\n');


%% ================= 本地函数 =================

%% ================= 辅助函数 =================
% 本脚本函数已拆为同目录独立文件：p09_run_cbr.m
% 原因：Octave 经 run() 执行的脚本，其文件内局部函数不可见。
