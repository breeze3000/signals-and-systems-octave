function y = p05_quantize_uniform_img(x, b)
  L = 2^b;
  step = 256/L;
  y = round(x/step)*step;
  y = min(255, max(0, y));
end
