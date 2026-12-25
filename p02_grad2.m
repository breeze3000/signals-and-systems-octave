function [gx, gy] = p02_grad2(I)
  gx = zeros(size(I));
  gy = zeros(size(I));
  gx(:, 2:end-1) = (I(:, 3:end) - I(:, 1:end-2))/2;
  gy(2:end-1, :) = (I(3:end, :) - I(1:end-2, :))/2;
end
