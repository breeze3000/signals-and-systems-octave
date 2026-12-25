function m = p02_border_mask(H, W, r)
  m = false(H, W);
  m(r+1:H-r, r+1:W-r) = true;
end
