const http = require('http');
const mongoose = require('mongoose');
const app = require('./app');
const { initializeSocket } = require('./socket');
const supportRoutes = require('./routes/support.routes');

app.use('/api/support', supportRoutes);

const server = http.createServer(app);
const io = initializeSocket(server);

const port = process.env.PORT || 4000;

server.listen(port, () => {
    console.log('='.repeat(50));
    console.log(`🚀 Server started successfully`);
    console.log(`   Port: ${port}`);
    console.log(`   Environment: ${process.env.NODE_ENV || 'development'}`);
    console.log(`   Time: ${new Date().toISOString()}`);
    console.log('='.repeat(50));
});

// Graceful shutdown handler
const gracefulShutdown = async (signal) => {
    console.log(`\n${signal} received. Starting graceful shutdown...`);
    
    // Stop accepting new connections
    server.close(() => {
        console.log('✓ HTTP server closed');
    });

    // Close Socket.IO connections
    if (io) {
        io.close(() => {
            console.log('✓ Socket.IO closed');
        });
    }

    try {
        // Close database connection
        await mongoose.connection.close(false);
        console.log('✓ Database connection closed');
        
        console.log('✓ Graceful shutdown complete');
        process.exit(0);
    } catch (err) {
        console.error('✗ Error during shutdown:', err.message);
        process.exit(1);
    }
};

// Listen for termination signals (Docker/Kubernetes)
process.on('SIGTERM', () => gracefulShutdown('SIGTERM'));
process.on('SIGINT', () => gracefulShutdown('SIGINT'));

// Handle uncaught errors
process.on('uncaughtException', (err) => {
    console.error('UNCAUGHT EXCEPTION:', err);
    gracefulShutdown('uncaughtException');
});

process.on('unhandledRejection', (reason, promise) => {
    console.error('UNHANDLED REJECTION at:', promise, 'reason:', reason);
    gracefulShutdown('unhandledRejection');
});