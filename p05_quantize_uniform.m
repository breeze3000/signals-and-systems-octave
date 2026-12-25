function y = p05_quantize_uniform(x, b)
  % 固定满量程 [-1, +1) 的均匀量化器
  % 台阶只由位数决定，与输入信号幅度无关 —— 这样小幅信号才会真正"量化崩溃"
  L = 2^b;
  step = 2/L;
  y = round(x/step)*step;
  y = min(1 - step/2, max(-1, y));
end
