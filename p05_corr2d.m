function r = p05_corr2d(A, B)
  a = A(:); b = B(:);
  a = a - mean(a); b = b - mean(b);
  d = sqrt(sum(a.^2)*sum(b.^2));
  if d == 0, r = 0; else, r = sum(a.*b)/d; end
end
