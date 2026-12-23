// 把麥克風音訊以 16 kHz / 16-bit PCM 每秒上傳一次到本機「老師聲紋鎖定」伺服器。
// 由 Flutter（lib/services/pcm_streamer_web.dart）透過 window.IAPcm 呼叫。
// 刻意關閉降噪／回音消除／自動增益，保留原始音訊；音量由伺服器端正規化。
(function () {
  const TARGET_RATE = 16000;
  let st = null;

  function resample(input, inRate) {
    if (inRate === TARGET_RATE) return input;
    const ratio = inRate / TARGET_RATE;
    const outLen = Math.floor(input.length / ratio);
    const out = new Float32Array(outLen);
    for (let i = 0; i < outLen; i++) {
      const pos = i * ratio;
      const i0 = Math.floor(pos);
      const i1 = Math.min(i0 + 1, input.length - 1);
      const f = pos - i0;
      out[i] = input[i0] * (1 - f) + input[i1] * f;
    }
    return out;
  }

  function flush(force) {
    if (!st || st.bufLen === 0) return;
    if (!force && st.bufLen < TARGET_RATE) return;
    const data = new Int16Array(st.bufLen);
    let p = 0;
    for (const c of st.buf) { data.set(c, p); p += c.length; }
    st.buf = [];
    st.bufLen = 0;
    const offset = st.sent;
    st.sent += data.length;
    const url = st.base + '/sessions/' + st.sid + '/audio?offset=' + offset;
    st.queue = st.queue.then(() =>
      fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/octet-stream' },
        body: data.buffer,
      }).then((r) => { if (!r.ok) throw new Error('HTTP ' + r.status); })
        .catch((e) => { st.errors++; st.lastError = String(e); })
    );
  }

  async function start(base, sid) {
    try {
      if (st) await stop();
      const stream = await navigator.mediaDevices.getUserMedia({
        // 不要覆寫 echoCancellation / noiseSuppression / autoGainControl：
        // 同一支麥克風若有串流關掉 AGC，Chrome 語音辨識拿到的音量也會變小而斷斷續續。
        audio: { channelCount: 1 },
      });
      const Ctx = window.AudioContext || window.webkitAudioContext;
      let ctx;
      try { ctx = new Ctx({ sampleRate: TARGET_RATE }); } catch (_) { ctx = new Ctx(); }
      if (ctx.state === 'suspended') await ctx.resume();
      const src = ctx.createMediaStreamSource(stream);
      const proc = ctx.createScriptProcessor(4096, 1, 1);
      const mute = ctx.createGain();
      mute.gain.value = 0;
      st = {
        base: base.replace(/\/+$/, ''), sid, stream, ctx, src, proc, mute,
        buf: [], bufLen: 0, sent: 0, errors: 0, lastError: null,
        queue: Promise.resolve(), firstSampleEpochMs: null,
      };
      proc.onaudioprocess = (e) => {
        if (!st) return;
        const input = e.inputBuffer.getChannelData(0);
        if (st.firstSampleEpochMs === null) {
          // 第一個取樣點的時間 ≈ 現在 − 這一塊緩衝的長度
          st.firstSampleEpochMs = Date.now() - (input.length / ctx.sampleRate) * 1000;
        }
        const x = resample(input, ctx.sampleRate);
        const i16 = new Int16Array(x.length);
        for (let i = 0; i < x.length; i++) {
          const s = Math.max(-1, Math.min(1, x[i]));
          i16[i] = s < 0 ? s * 0x8000 : s * 0x7fff;
        }
        st.buf.push(i16);
        st.bufLen += i16.length;
        flush(false);
      };
      src.connect(proc);
      proc.connect(mute);
      mute.connect(ctx.destination);
      // 等第一塊音訊進來才算開始，Flutter 端才知道時間基準
      for (let i = 0; i < 50 && st.firstSampleEpochMs === null; i++) {
        await new Promise((r) => setTimeout(r, 20));
      }
      return JSON.stringify({ ok: true, firstSampleEpochMs: st.firstSampleEpochMs, sampleRate: ctx.sampleRate });
    } catch (e) {
      st = null;
      return JSON.stringify({ ok: false, error: String(e) });
    }
  }

  async function stop() {
    if (!st) return JSON.stringify({ ok: true, sent: 0, errors: 0 });
    const s = st;
    try { s.proc.disconnect(); s.src.disconnect(); s.mute.disconnect(); } catch (_) {}
    flush(true);
    st = s; // flush 需要 st
    await s.queue;
    st = null;
    try { s.stream.getTracks().forEach((t) => t.stop()); } catch (_) {}
    try { await s.ctx.close(); } catch (_) {}
    return JSON.stringify({ ok: true, sent: s.sent, errors: s.errors, lastError: s.lastError });
  }

  function info() {
    if (!st) return JSON.stringify({ running: false });
    return JSON.stringify({
      running: true, seconds: st.sent / TARGET_RATE, errors: st.errors, lastError: st.lastError,
    });
  }

  window.IAPcm = { start, stop, info };
})();
