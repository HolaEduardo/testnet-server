
#start quorum servers, abrir 1 ventana con 4 terminates
$env:WALLET_ID="demos-quorum"; $env:PORT="4000"; npm start
$env:WALLET_ID="agora-quorum"; $env:PORT="4001"; npm start
$env:WALLET_ID="namos-quorum"; $env:PORT="4002"; npm start
$env:WALLET_ID="kritos-quorum"; $env:PORT="4003"; npm start


#start quorum servers
$env:WALLET_ID="demos-bank"; $env:PORT="4004"; npm start
$env:WALLET_ID="agora-bank"; $env:PORT="4005"; npm start
$env:WALLET_ID="namos-bank"; $env:PORT="4006"; npm start
$env:WALLET_ID="kritos-bank"; $env:PORT="4007"; npm start


