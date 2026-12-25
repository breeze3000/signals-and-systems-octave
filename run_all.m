% run_all.m
% 依次运行第 1-10 章全部 Octave 实验脚本
% 用法：octave run_all.m
% 说明：若某个脚本在低版本 Octave 下因脚本内局部函数报错，
%       请改为单独运行该脚本，例如 octave exp06_diff_motion.m

more off;

% ---- 绘图后端：qt 支持离屏 print，缺失时保持默认 ----
try
  graphics_toolkit('qt');
catch
  % qt 不可用则维持当前默认后端
end
scripts = { ...
  'exp01_bandwidth.m',        % 第1章 采样定理与 MIPI 带宽
  'exp02_denoise_tradeoff.m', % 第2章 卷积与降噪权衡
  'exp03_flicker_fft.m',      % 第3章 频域分析与抗闪烁
  'exp04_dct_energy.m',       % 第4章 正交变换与能量集中
  'exp05_quantization.m',     % 第5章 量化噪声与 INT8
  'exp06_diff_motion.m',      % 第6章 一阶差分与 AOV 运动检测
  'exp07_resample_alias.m',   % 第7章 重采样与抗混叠
  'exp08_correlation_me.m',   % 第8章 互相关与运动估计
  'exp09_rate_control.m',     % 第9章 反馈控制与码率控制
  'exp10_noise_model.m'};     % 第10章 随机信号与噪声抑制

t_all = tic;
% 注意：run() 与被运行脚本共享工作区，脚本内部的 for 循环变量（如 i）
% 会覆盖本文件的计数器，故此处用独立变量名 si 并以 while 循环驱动
si = 1;
n_scripts = numel(scripts);
while si <= n_scripts
  printf('\n\n');
  printf('##################################################\n');
  printf('# [%d/%d] %s\n', si, n_scripts, scripts{si});
  printf('##################################################\n');
  t_one = tic;
  try
    run(scripts{si});
    printf('\n[%d/%d] %s 用时 %.2f s\n', si, n_scripts, scripts{si}, toc(t_one));
  catch err
    printf('\n[%d/%d] %s 运行失败：%s\n', si, n_scripts, scripts{si}, err.message);
  end
  si = si + 1;
end

printf('\n\n==================================================\n');
printf('全部实验结束，总用时 %.2f s\n', toc(t_all));
printf('绘图输出目录：%s\n', fullfile(pwd, 'out'));
printf('==================================================\n');
