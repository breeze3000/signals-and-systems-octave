function v = p10_box_filter(img, k)
% k x k 均值滤波（积分图实现，边界按有效像素数归一化，无工具箱依赖）
% img : 二维图像
% k   : 窗口边长（奇数建议）
% v   : 滤波结果，与 img 同尺寸
  [H, W] = size(img);
  r = floor(k/2);
  P = zeros(H+1, W+1);
  P(2:end, 2:end) = cumsum(cumsum(img, 1), 2);
  y1 = max(1, (1:H)' - r);  y2 = min(H, (1:H)' + r);
  x1 = max(1, (1:W) - r);   x2 = min(W, (1:W) + r);
  S = P(y2+1, x2+1) - P(y1, x2+1) - P(y2+1, x1) + P(y1, x1);
  cnt = (y2 - y1 + 1) .* (x2 - x1 + 1);
  v = S ./ cnt;
end
