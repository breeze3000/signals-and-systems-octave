function m = p10_medfilt3x3(img)
% 3x3 中值滤波（无工具箱依赖，不依赖 padarray）
% 边界采用复制填充
  [H, W] = size(img);
  p = [img(1,:); img; img(end,:)];
  p = [p(:,1), p, p(:,end)];
  m = zeros(H, W);
  for y = 1:H
    for x = 1:W
      blk = p(y:y+2, x:x+2);
      s = sort(blk(:));
      m(y, x) = s(5);
    end
  end
end
