import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import * as express from 'express';
import {WalletService} from './services/walletServices/wallet.service';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  app.enableCors();
  app.use(express.json({ limit: '10mb' }));
  app.use(express.urlencoded({ limit: '10mb', extended: true }));

  await app.listen(3000, "0.0.0.0");
  console.log(`LINEAL QORUM SIGNER`);
  console.log(`${'='.repeat(70)}`);

  // Inicializar WalletService DESPUÉS de que el servidor esté escuchando
  const walletService = app.get(WalletService);
  await walletService.initializeWeb3Auth();
}
bootstrap();
