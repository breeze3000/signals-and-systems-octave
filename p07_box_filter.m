function J = p07_box_filter(I, k)
  % 均值滤波，用积分图实现 O(H*W)，核再大也不增加运算量
  [H, W] = size(I);
  r = floor(k/2);
  P = zeros(H+1, W+1);
  P(2:end, 2:end) = cumsum(cumsum(I, 1), 2);
  y1 = max(1, (1:H)' - r);
  y2 = min(H, (1:H)' + r);
  x1 = max(1, (1:W) - r);
  x2 = min(W, (1:W) + r);
  S = P(y2+1, x2+1) - P(y1, x2+1) - P(y2+1, x1) + P(y1, x1);
  cnt = (y2 - y1 + 1) .* (x2 - x1 + 1);
  J = S ./ cnt;
end
