function [P, f] = p03_amp_spectrum(y, fs)
  y = y(:) - mean(y);
  N = numel(y);
  Y = fft(y);
  P = abs(Y)/N*2;        % 单边幅度谱
  P = P(1:floor(N/2)+1);
  f = (0:floor(N/2))'*fs/N;
  P(1) = P(1)/2;         % DC 不乘 2
end
