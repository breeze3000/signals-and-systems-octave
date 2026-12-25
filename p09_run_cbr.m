function [QP, BUF, RATE] = p09_run_cbr(s_complex, K_RATE, BUDGET, BUF_MAX, BUF_INIT, KP, KI)
  NF = numel(s_complex);
  QP = 26*ones(NF,1); BUF = zeros(NF,1); RATE = zeros(NF,1);
  BUF(1) = BUF_INIT;
  integ = 0;
  for t = 2:NF
    err = (BUF(t-1) - BUF_MAX/2)/BUF_MAX;
    integ = max(-5, min(5, integ + err));
    dqp = KP*err + KI*integ;
    QP(t) = round(26 + dqp);
    QP(t) = max(QP(t-1)-2, min(QP(t-1)+2, QP(t)));
    QP(t) = max(10, min(51, QP(t)));
    r = max(500, K_RATE*s_complex(t)*2^(-(QP(t)-26)/6));
    RATE(t) = r;
    BUF(t) = max(0, min(BUF_MAX*1.2, BUF(t-1) + (r - BUDGET)));
  end
end
