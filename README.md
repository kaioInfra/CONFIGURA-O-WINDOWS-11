# CONFIGURAÇÃO WINDOWS 11

Kit em PowerShell que padroniza o Windows 11 Pro depois da formatação: programas, interface, energia, rede, privacidade e conta local.

## Como usar

1. Copie `autounattend.xml` e a pasta `kit` para a raiz do pendrive de instalação.
2. Troque `TroqueEstaSenha` no `autounattend.xml`.
3. Ajuste o bloco `$Config` em `kit/Configurar.ps1`.
4. Instale o Windows. Em um PC já instalado, execute `kit/CONFIGURAÇÃO WINDOWS 11.bat`.

Opcional: `kit/fundo.jpg` define o papel de parede e a tela de bloqueio.

## Atenção

Por padrão o kit desativa o Controle Inteligente de Aplicativos, permite logon de convidado SMB, deixa de exigir assinatura SMB e volta ao aviso antigo do RDP. Revise essas opções antes de usar.

Teste em uma máquina virtual antes de usar em um computador real.

Mais detalhes na pasta `docs`.
