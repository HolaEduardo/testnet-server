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

  // Necesario si estás detrás de nginx / cloudflare / load balancer
  // para que Host y X-Forwarded-Host sean confiables
  app.getHttpAdapter().getInstance().set('trust proxy', true);

  // 1) CORS: solo orígenes *.qorum.one
  app.enableCors({
    origin: (origin, callback) => {
      // Sin Origin = peticiones server-to-server / curl; el guard de abajo decide
      if (!origin) return callback(null, true);
      if (isAllowedHost(origin)) return callback(null, true);
      return callback(new Error('Origen no permitido por CORS'), false);
    },
    credentials: true,
  });

  // 2) Guard de dominio: valida el header Host (a qué dominio llegó la petición)
  app.use((req: Request, res: Response, next: NextFunction) => {
    const host = (req.headers['x-forwarded-host'] as string) || req.headers.host;
    const origin = req.headers.origin as string | undefined;

    // El Host debe ser *.qorum.one
    if (!isAllowedHost(host)) {
      return res.status(403).json({ message: 'Dominio no permitido' });
    }

    // Si viene Origin (navegador), también debe ser *.qorum.one
    if (origin && !isAllowedHost(origin)) {
      return res.status(403).json({ message: 'Origen no permitido' });
    }

    next();
  });

  // Aumentar límites para bytecodes grandes (Seguridad Bancaria)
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

  console.log(`\n${'='.repeat(70)}`);
  console.log(`🚀 QORUM IDENTITY SERVER - MULTI-WALLET MODE`);
  console.log(`${'='.repeat(70)}`);
  console.log(`📍 URL: http://localhost:${port}`);
  console.log(`🆔 Identity: ${walletId}`);
  console.log(`🔐 Capacidad: 6 Identidades (Signers + Council)`);
  console.log(`🌐 Dominios permitidos: qorum.one y *.qorum.one`);
  console.log(`${'='.repeat(70)}\n`);
}
bootstrap();