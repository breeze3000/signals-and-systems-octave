function J = p02_bilateral(I, sigma_s, sigma_r)
  [H, W] = size(I);
  R = ceil(3*sigma_s);
  [X, Y] = meshgrid(-R:R, -R:R);
  Gs = exp(-(X.^2 + Y.^2)/(2*sigma_s^2));
  % 边界复制填充
  Ip = I;
  Ip = [Ip(1*ones(R,1), :) ; Ip ; Ip(end*ones(R,1), :)];
  Ip = [Ip(:, 1*ones(1,R)) , Ip , Ip(:, end*ones(1,R))];
  J = zeros(H, W);
  for y = 1:H
    for x = 1:W
      win = Ip(y:y+2*R, x:x+2*R);
      dc = win - I(y, x);
      Gr = exp(-(dc.^2)/(2*sigma_r^2));
      w = Gs .* Gr;
      J(y, x) = sum(sum(w .* win))/sum(w(:));
    end
  end
end
