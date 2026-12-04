# OTP for Cloud Run: the graph is built beforehand (build-graph.sh) and baked
# into the image, so the server only loads it (~10 s) instead of building it.
#
#   docker build -t otp backend/otp   (with work/otp.jar and work/graph.obj)
FROM eclipse-temurin:21-jre-noble

WORKDIR /var/otp
COPY work/otp.jar /opt/otp.jar
COPY work/graph.obj router-config.json otp-config.json ./

# Cloud Run gives PORT (8080 by default, the same as OTP's).
# The heap follows the container's memory; serial GC: less memory and less
# work for one or two CPUs.
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+UseSerialGC -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
CMD ["sh", "-c", "exec java -jar /opt/otp.jar --load --serve --port ${PORT:-8080} /var/otp"]
