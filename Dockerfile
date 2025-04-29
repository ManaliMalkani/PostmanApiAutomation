FROM amazoncorretto:8u372
WORKDIR /app
COPY target/*.jar app.jar
COPY init.sh . 
RUN chmod +x init.sh
CMD [ "sh", "init.sh"]
EXPOSE 80