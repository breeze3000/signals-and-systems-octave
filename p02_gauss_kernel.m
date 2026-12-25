function k = p02_gauss_kernel(n, sigma)
  r = (n-1)/2;
  [X, Y] = meshgrid(-r:r, -r:r);
  k = exp(-(X.^2 + Y.^2)/(2*sigma^2));
  k = k / sum(k(:));
end
