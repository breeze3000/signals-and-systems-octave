function s = p04_jpeg_scale(qp)
  % 简化映射：QP 对应 JPEG 质量因子的量化缩放
  % QP 26 对应 scale 1.0（基准），每 +6 翻倍
  s = 2^((qp-26)/6);
end
