// 麥克風音量監測（只讀音量，不錄音、不上傳）
// 用途：Chrome 語音辨識偶爾會「卡住」——人還在講，辨識卻長時間沒有結果。
// 有了即時音量，App 才能分辨「真的沒人講」和「Chrome 卡住了」，卡住時立刻重啟。
(function () {
  let st = null;

  async function start() {
    try {
      if (st) return true;
      // 與語音辨識相同的預設處理（含 AGC），不要覆寫，避免影響辨識音量
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const Ctx = window.AudioContext || window.webkitAudioContext;
      const ctx = new Ctx();
      if (ctx.state === 'suspended') await ctx.resume();
      const src = ctx.createMediaStreamSource(stream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 1024;
      src.connect(analyser);
      st = { stream, ctx, analyser, buf: new Float32Array(analyser.fftSize) };
      return true;
    } catch (e) {
      st = null;
      return false;
    }
  }

  // 回傳最近一小段音訊的 RMS（0~1）
  function level() {
    if (!st) return 0;
    st.analyser.getFloatTimeDomainData(st.buf);
    let sum = 0;
    for (let i = 0; i < st.buf.length; i++) sum += st.buf[i] * st.buf[i];
    return Math.sqrt(sum / st.buf.length);
  }

  async function stop() {
    if (!st) return;
    const s = st;
    st = null;
    try { s.stream.getTracks().forEach((t) => t.stop()); } catch (_) {}
    try { await s.ctx.close(); } catch (_) {}
  }

  window.IAMic = { start, level, stop };
})();
