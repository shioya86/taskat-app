# Taskat の API の定義を、Swagger UI でブラウザから見るためのイメージ。
# 使い方：リポジトリの最上位で docker build -t taskat-swagger-ui tools/swagger-ui を実行し、docker run --rm -p 8080:8080 taskat-swagger-ui で起動して http://localhost:8080 を開く。
#
# Swagger UI は、ブラウザが http://127.0.0.1:47600/api/openapi.yaml から定義を読み込む。
# そのため、Taskat のアプリを起動しておく必要がある。
FROM swaggerapi/swagger-ui:v5.36.0

ENV URL=http://127.0.0.1:47600/api/openapi.yaml

# 「Try it out」のボタンを出さない。Taskat の API は、ブラウザで開いたページからの要求を拒むため、押しても失敗する。
ENV SUPPORTED_SUBMIT_METHODS=[]
