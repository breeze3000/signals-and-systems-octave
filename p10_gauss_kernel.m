function k = p10_gauss_kernel(s)
% 高斯核（无工具箱依赖）
% s : 高斯标准差（像素）
% k : 归一化后的 (2r+1)x(2r+1) 核矩阵
  r = max(1, ceil(3*s));
  [x, y] = meshgrid(-r:r, -r:r);
  k = exp(-(x.^2 + y.^2)/(2*s^2));
  k = k/sum(k(:));
end
