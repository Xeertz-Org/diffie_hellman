// Use the real worker and change only its outgoing messages.
import '../../packages/diffie_hellman_native/assets/runtime.mjs';

const send = self.postMessage.bind(self);
self.postMessage = message => {
  const mismatch = new URL(self.location.href).searchParams.get('mismatch');
  if (mismatch && !message.id) {
    message.bytes[mismatch === 'version' ? 0 : 1] ^= 1;
  }
  if (message.id && !message.handle) {
    if (!message.bytes) throw new Error('Test worker disconnected on close');
    const key = message.second ?? message.bytes;
    if (message.second) message.second = key.subarray(1);
    else message.bytes = key.subarray(1);
  }
  send(message);
};
