import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import * as express from 'express';
import {WalletService} from './services/walletServices/wallet.service';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  app.enableCors();

  // Aumentar límites para bytecodes grandes (Seguridad Bancaria)
  app.use(express.json({ limit: '10mb' }));
  app.use(express.urlencoded({ limit: '10mb', extended: true }));

  // NOTA: /.well-known/* es servido por ServerWalletController

  // Capturar walletId y puerto de argumentos o entorno
  const args = process.argv.slice(2);
  const getArg = (name: string) => {
    const found = args.find((arg) => arg.startsWith(`--${name}=`));
    if (found) return found.split('=')[1];
    const index = args.indexOf(`--${name}`);
    return index !== -1 ? args[index + 1] : null;
  };

  const walletId = getArg('walletId') || process.env.WALLET_ID || 'server-uno';
  const port = getArg('port') || process.env.PORT || 4001;

  await app.listen(port, "0.0.0.0");

  console.log(`\n${'='.repeat(70)}`);
  console.log(`🚀 QORUM IDENTITY SERVER - MULTI-WALLET MODE`);
  console.log(`${'='.repeat(70)}`);
  console.log(`📍 URL: http://localhost:${port}`);
  console.log(`🆔 Identity: ${walletId}`);
  console.log(`🔐 Capacidad: 6 Identidades (Signers + Council)`);
  console.log(`${'='.repeat(70)}\n`);

  // Inicializar WalletService DESPUÉS de que el servidor esté escuchando
  const walletService = app.get(WalletService);
  await walletService.initializeWeb3Auth();
}
bootstrap();
