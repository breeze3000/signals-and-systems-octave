function [best_mv, count] = p08_full_search_sad(ref, cur, y0, x0, B, R)
  [H, W] = size(ref);
  blk = cur(y0:y0+B-1, x0:x0+B-1);
  best = inf; best_mv = [0 0]; count = 0;
  for dy = -R:R
    for dx = -R:R
      yy = y0 + dy; xx = x0 + dx;
      if yy < 1 || xx < 1 || yy+B-1 > H || xx+B-1 > W, continue; end
      cand = ref(yy:yy+B-1, xx:xx+B-1);
      s = sum(sum(abs(blk - cand)));
      count = count + 1;
      if s < best
        best = s; best_mv = [dx dy];
      end
    end
  end
end
