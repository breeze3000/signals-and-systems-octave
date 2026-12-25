function [P, f] = p05_amp_spectrum(y, fs)
  y = y(:) - mean(y);
  N = numel(y);
  Y = fft(y);
  P = abs(Y)/N*2;
  P = P(1:floor(N/2)+1);
  f = (0:floor(N/2))'*fs/N;
end
