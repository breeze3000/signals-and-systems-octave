function C = p04_dct_matrix(N)
  C = zeros(N, N);
  for k = 0:N-1
    if k == 0
      a = sqrt(1/N);
    else
      a = sqrt(2/N);
    end
    for n = 0:N-1
      C(k+1, n+1) = a*cos(pi*(2*n+1)*k/(2*N));
    end
  end
end
