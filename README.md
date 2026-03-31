# Nginx-Log-Analyser
The goal of this project is to help you practice some basic shell scripting skills. You will write a simple tool to analyze logs from the command line.


1. Créer le fichier :
bash
Copy
nano nginx-log-analyzer.sh
chmod +x nginx-log-analyzer.sh

2. Télécharger un fichier de log de test :
bash
Copy
# Exemple avec un log sample
wget https://raw.githubusercontent.com/elastic/examples/master/Common%20Data%20Formats/nginx_logs/nginx_logs
./nginx-log-analyzer.sh nginx_logs

3. Utilisation :
bash
Copy
# Analyse complète
./nginx-log-analyzer.sh /var/log/nginx/access.log

# Options spécifiques
./nginx-log-analyzer.sh access.log --ip          # Top IP uniquement
./nginx-log-analyzer.sh access.log --path        # Top chemins uniquement
./nginx-log-analyzer.sh access.log --status      # Top codes HTTP
./nginx-log-analyzer.sh access.log --errors      # Erreurs 4xx/5xx uniquement

https://roadmap.sh/projects/nginx-log-analyser
