function g = p03_gain_at(f_mod, Te)
  x = f_mod*Te;
  if abs(x) < 1e-12
    g = 1;
  else
    g = abs(sin(pi*x)/(pi*x));
  end
end
