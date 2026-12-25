function [best_mv, count] = p08_full_search_ncc(ref, cur, y0, x0, B, R)
  [H, W] = size(ref);
  blk = cur(y0:y0+B-1, x0:x0+B-1);
  blk = blk - mean(blk(:));
  nb = sqrt(sum(blk(:).^2));
  best = -inf; best_mv = [0 0]; count = 0;
  for dy = -R:R
    for dx = -R:R
      yy = y0 + dy; xx = x0 + dx;
      if yy < 1 || xx < 1 || yy+B-1 > H || xx+B-1 > W, continue; end
      cand = ref(yy:yy+B-1, xx:xx+B-1);
      cand = cand - mean(cand(:));
      nc = sqrt(sum(cand(:).^2));
      if nc == 0, continue; end
      s = sum(sum(blk.*cand))/(nb*nc);
      count = count + 1;
      if s > best, best = s; best_mv = [dx dy]; end
    end
  end
end
