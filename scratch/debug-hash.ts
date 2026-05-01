import { createPublicClient, http, type Hex, parseAbiItem } from 'viem';
import { baseSepolia } from 'viem/chains';

async function debugHash() {
    const txHash = '0x65c6c0a5475a06ce049473d593e8119834f59a4f3a3658ae581d9d68d8351895' as Hex;
    
    const client = createPublicClient({
        chain: baseSepolia,
        transport: http('https://sepolia.base.org')
    });

    console.log(`🔎 Inspeccionando logs de la transacción: ${txHash}...`);

    try {
        const receipt = await client.getTransactionReceipt({ hash: txHash });
        
        receipt.logs.forEach((log, index) => {
            // Evento ActionConfirmed: 0xbc9753cf3d526725c425068c2040206cc37ba734f24a64b8b4f7dea6aaac52ff
            if (log.topics[0] === '0xbc9753cf3d526725c425068c2040206cc37ba734f24a64b8b4f7dea6aaac52ff') {
                console.log(`\n✨ EVENTO ENCONTRADO (Log ${index}):`);
                console.log(`📍 Hash Real en Contrato: ${log.topics[1]}`);
                if (log.topics[2]) {
                    console.log(`👤 Firmante Detectado: 0x${log.topics[2].slice(26)}`);
                }
            }
        });

        if (receipt.logs.length === 0) {
            console.log('❌ No se encontraron logs en esta transacción.');
        }
        
    } catch (e) {
        console.error('❌ Error:', e);
    }
}

debugHash();
