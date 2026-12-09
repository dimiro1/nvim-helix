import { create } from './handlers';

const router = {
  post(path: string, handler: (c: unknown) => unknown) {
    return { path, handler };
  },
};

router.post('/orders', create);
