function s = p07_block_std(I, n)
  [H, W] = size(I);
  vals = [];
  for y = 1:n:H-n+1
    for x = 1:n:W-n+1
      blk = I(y:y+n-1, x:x+n-1);
      vals(end+1) = std(blk(:)); %#ok<AGROW>
    end
  end
  s = vals;
end
