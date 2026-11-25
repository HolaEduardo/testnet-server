import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';

const ALLOWED_HOST_REGEX = /^([a-z0-9-]+\.)*qorum\.one$/i;

function isAllowedHost(value?: string | null): boolean {
  if (!value) return false;
  try {
    const hostname = value.includes('://')
      ? new URL(value).hostname
      : value.split(':')[0];
    return ALLOWED_HOST_REGEX.test(hostname);
  } catch {
    return false;
  }
}

async function bootstrap() {
  const debug = String(process.env.DEBUG ?? '').trim().toLowerCase() === 'true';

  const app = await NestFactory.create(AppModule);

  app.enableCors({
    origin: debug
      ? true
      : (origin, cb) => cb(null, isAllowedHost(origin ?? '')),
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    allowedHeaders: ['Content-Type', 'Accept', 'Authorization', 'q-institution-id'],
    credentials: true,
  });

  const args = process.argv.slice(2);
  const getArg = (name: string) => {
    const found = args.find((arg) => arg.startsWith(`--${name}=`));
    if (found) return found.split('=')[1];
    const index = args.indexOf(`--${name}`);
    return index !== -1 ? args[index + 1] : null;
  };

  const port = getArg('port') || process.env.PORT || 3999;
  const host = debug ? '0.0.0.0' : '127.0.0.1';

  await app.listen(port, host);
  console.log(`QORUM IDENTITY SERVER - MULTI-WALLET MODE`);
  console.log(`Escuchando en ${host}:${port}`);
  if (debug) {
    console.warn('⚠️  DEBUG=true: CORS abierto a cualquier origen y escuchando en 0.0.0.0');
  }
}
bootstrap();