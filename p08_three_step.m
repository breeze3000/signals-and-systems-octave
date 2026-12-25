function [best_mv, count] = p08_three_step(ref, cur, y0, x0, B, R)
  % 三步搜索（TSS）：初始步长 4，每轮 9 点，步长逐轮减半
  % 起始步长固定为 2 的幂，保证所有候选偏移量都是整数像素
  [H, W] = size(ref);
  blk = cur(y0:y0+B-1, x0:x0+B-1);
  cx = 0; cy = 0; count = 0;
  step = min(4, 2^floor(log2(max(1, R))));
  while step >= 1
    best = inf; bx = cx; by = cy;
    for dy = -step:step:step
      for dx = -step:step:step
        yy = y0 + cy + dy; xx = x0 + cx + dx;
        if yy < 1 || xx < 1 || yy+B-1 > H || xx+B-1 > W, continue; end
        cand = ref(yy:yy+B-1, xx:xx+B-1);
        s = sum(sum(abs(blk - cand)));
        count = count + 1;
        if s < best, best = s; bx = cx+dx; by = cy+dy; end
      end
    end
    cx = bx; cy = by;
    step = step/2;
  end
  best_mv = [cx cy];
end
