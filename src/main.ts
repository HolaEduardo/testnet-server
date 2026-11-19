import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import * as express from 'express';
import { Request, Response, NextFunction } from 'express';

// Coincide con qorum.one y cualquier subdominio (a.qorum.one, a.b.qorum.one)
const ALLOWED_HOST_REGEX = /^([a-z0-9-]+\.)*qorum\.one$/i;

function isAllowedHost(value?: string | null): boolean {
  if (!value) return false;
  try {
    // Acepta tanto "https://app.qorum.one" como "app.qorum.one:4001"
    const hostname = value.includes('://')
      ? new URL(value).hostname
      : value.split(':')[0];
    return ALLOWED_HOST_REGEX.test(hostname);
  } catch {
    return false;
  }
}

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  app.enableCors({
    origin: true,
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    allowedHeaders: ['Content-Type', 'Accept', 'Authorization', 'q-institution-id'],
    credentials: true,
  });

  app.use(express.json({ limit: '10mb' }));
  app.use(express.urlencoded({ limit: '10mb', extended: true }));

  const args = process.argv.slice(2);
  const getArg = (name: string) => {
    const found = args.find((arg) => arg.startsWith(`--${name}=`));
    if (found) return found.split('=')[1];
    const index = args.indexOf(`--${name}`);
    return index !== -1 ? args[index + 1] : null;
  };

  const walletId = getArg('walletId') || process.env.WALLET_ID || 'server-uno';
  const port = getArg('port') || process.env.PORT || 4001;

  await app.listen(port, '0.0.0.0');

  console.log(`QORUM IDENTITY SERVER - MULTI-WALLET MODE`);
}
bootstrap();