`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Engineer: Gabriel J. Silva
// 
// Create Date: 10/18/2026 07:36:39 PM
// Design Name: HDMI Vertical Bars 
// Module Name: video_tim_pat_gen
// Project Name: HDMI_bars_project
// Target Devices: PYNQ Z-1, ZYNQ XC7Z020-1CLG400C
// Tool Versions: 2023.2
// Description: Sets timing for video; Establishes a simple "pattern generator" that creates RGB bars on display
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module video_tim_pat_gen(
        input pixel_clk,                // 74.25 MHz
        input rst,
        input set_minute,               // Button to set minute
        input set_hour,                 // Button to set hour
        output vid_pVDE,                // Video Data Enable
        output vid_pHSync,              // Horiztonal Sync
        output vid_pVSync,              // Vertical Sync
        output reg [23:0] vid_Data      // Data: [23:16] red, [15:8] blue, [7:0] green
    );
    
    // Clock Freq Parameters
    parameter CLK_FREQ = 74_250_000;
    parameter HALF_CLK_FREQ = 37_125_000;
    parameter [32:0] ONE_MINUTE = 33'd4_455_000_000;
   
    // DISPLAY DIMENSIONS - standard VESA or CEA timing parameters
    // In this case 1280x720 @ 60Hz
    // HORIZONTAL PARAMETERS
    parameter H_ACT = 1280;
    parameter H_FRO = 110;
    parameter H_SYN = 40;
    parameter H_BAC = 220;
    parameter H_TOT = H_ACT + H_FRO + H_SYN + H_BAC;
    
    //VERTICAL PARAMETERS
    parameter V_ACT = 720;
    parameter V_FRO = 5;
    parameter V_SYN = 5;
    parameter V_BAC = 20;
    parameter V_TOT = V_ACT + V_FRO + V_SYN + V_BAC;
    
    // Horizontal and Vertical Counters
    reg [$clog2(H_TOT)-1:0] h_cnt;
    reg [$clog2(V_TOT)-1:0] v_cnt;
       
    // RGB 
    reg [7:0] red;
    reg [7:0] green;
    reg [7:0] blue;

    // Timer Variable
    reg [32:0] timer = 0;
    
    // Hour and Minute Hand Sync Variables
    reg hour_sync0;
    reg hour_sync1;
    reg hour_lock = 0;
    reg [25:0] hour_timer;
    reg [5:0] hour_btn_cnt;
    reg min_sync0;
    reg min_sync1;
    reg min_lock = 0;
    reg [25:0] min_timer;
    reg [5:0] min_btn_cnt;
    
    // Hour Indicator Coordinate LUT; Column 0 = Horizontal; Column 1 = Vertical;
    reg [10:0] hour_loc [0:11][0:1];
    reg [10:0] min_loc [0:59][0:1];
    
    // Valid Hour Marker and Hand flags; Hour Hand Calculation Bits
    reg hour_marker_pixel;
    reg hour_hand_pixel;
    reg min_hand_pixel;
    reg signed [12:0] hour_dx = 0, hour_dy = 0, hour_qx = 0, hour_qy = 0;
    reg signed [12:0] min_dx = 0, min_dy = 0, min_qx = 0, min_qy = 0;
    reg signed [26:0] hour_cross = 0, hour_dot = 0, hour_length = 0;
    reg signed [26:0] min_cross = 0, min_dot = 0, min_length = 0;
    integer i;
    
    initial begin
        hour_loc[0][0]  = 11'd640; hour_loc[0][1] = 11'd60;
        hour_loc[1][0]  = 11'd790; hour_loc[1][1] = 11'd100;
        hour_loc[2][0]  = 11'd900; hour_loc[2][1] = 11'd210;
        hour_loc[3][0]  = 11'd940; hour_loc[3][1] = 11'd360;
        hour_loc[4][0]  = 11'd900; hour_loc[4][1] = 11'd510;
        hour_loc[5][0]  = 11'd790; hour_loc[5][1] = 11'd620;
        hour_loc[6][0]  = 11'd640; hour_loc[6][1] = 11'd660;
        hour_loc[7][0]  = 11'd490; hour_loc[7][1] = 11'd620;
        hour_loc[8][0]  = 11'd380; hour_loc[8][1] = 11'd510;
        hour_loc[9][0]  = 11'd340; hour_loc[9][1] = 11'd360;
        hour_loc[10][0] = 11'd380; hour_loc[10][1] = 11'd210;
        hour_loc[11][0] = 11'd490; hour_loc[11][1] = 11'd100;
    end
    
    initial begin
        min_loc[0][0]  = 11'd640; min_loc[0][1]  = 11'd60;
        min_loc[1][0]  = 11'd671; min_loc[1][1]  = 11'd62;
        min_loc[2][0]  = 11'd702; min_loc[2][1]  = 11'd67;
        min_loc[3][0]  = 11'd733; min_loc[3][1]  = 11'd75;
        min_loc[4][0]  = 11'd762; min_loc[4][1]  = 11'd86;
        min_loc[5][0]  = 11'd790; min_loc[5][1]  = 11'd100;
        min_loc[6][0]  = 11'd816; min_loc[6][1]  = 11'd117;
        min_loc[7][0]  = 11'd841; min_loc[7][1]  = 11'd137;
        min_loc[8][0]  = 11'd863; min_loc[8][1]  = 11'd159;
        min_loc[9][0]  = 11'd883; min_loc[9][1]  = 11'd184;
        min_loc[10][0] = 11'd900; min_loc[10][1] = 11'd210;
        min_loc[11][0] = 11'd914; min_loc[11][1] = 11'd238;
        min_loc[12][0] = 11'd925; min_loc[12][1] = 11'd267;
        min_loc[13][0] = 11'd933; min_loc[13][1] = 11'd298;
        min_loc[14][0] = 11'd938; min_loc[14][1] = 11'd329;
        min_loc[15][0] = 11'd940; min_loc[15][1] = 11'd360;
        min_loc[16][0] = 11'd938; min_loc[16][1] = 11'd391;
        min_loc[17][0] = 11'd933; min_loc[17][1] = 11'd422;
        min_loc[18][0] = 11'd925; min_loc[18][1] = 11'd453;
        min_loc[19][0] = 11'd914; min_loc[19][1] = 11'd482;
        min_loc[20][0] = 11'd900; min_loc[20][1] = 11'd510;
        min_loc[21][0] = 11'd883; min_loc[21][1] = 11'd536;
        min_loc[22][0] = 11'd863; min_loc[22][1] = 11'd561;
        min_loc[23][0] = 11'd841; min_loc[23][1] = 11'd583;
        min_loc[24][0] = 11'd816; min_loc[24][1] = 11'd603;
        min_loc[25][0] = 11'd790; min_loc[25][1] = 11'd620;
        min_loc[26][0] = 11'd762; min_loc[26][1] = 11'd634;
        min_loc[27][0] = 11'd733; min_loc[27][1] = 11'd645;
        min_loc[28][0] = 11'd702; min_loc[28][1] = 11'd653;
        min_loc[29][0] = 11'd671; min_loc[29][1] = 11'd658;
        min_loc[30][0] = 11'd640; min_loc[30][1] = 11'd660;
        min_loc[31][0] = 11'd609; min_loc[31][1] = 11'd658;
        min_loc[32][0] = 11'd578; min_loc[32][1] = 11'd653;
        min_loc[33][0] = 11'd547; min_loc[33][1] = 11'd645;
        min_loc[34][0] = 11'd518; min_loc[34][1] = 11'd634;
        min_loc[35][0] = 11'd490; min_loc[35][1] = 11'd620;
        min_loc[36][0] = 11'd464; min_loc[36][1] = 11'd603;
        min_loc[37][0] = 11'd439; min_loc[37][1] = 11'd583;
        min_loc[38][0] = 11'd417; min_loc[38][1] = 11'd561;
        min_loc[39][0] = 11'd397; min_loc[39][1] = 11'd536;
        min_loc[40][0] = 11'd380; min_loc[40][1] = 11'd510;
        min_loc[41][0] = 11'd366; min_loc[41][1] = 11'd482;
        min_loc[42][0] = 11'd355; min_loc[42][1] = 11'd453;
        min_loc[43][0] = 11'd347; min_loc[43][1] = 11'd422;
        min_loc[44][0] = 11'd342; min_loc[44][1] = 11'd391;
        min_loc[45][0] = 11'd340; min_loc[45][1] = 11'd360;
        min_loc[46][0] = 11'd342; min_loc[46][1] = 11'd329;
        min_loc[47][0] = 11'd347; min_loc[47][1] = 11'd298;
        min_loc[48][0] = 11'd355; min_loc[48][1] = 11'd267;
        min_loc[49][0] = 11'd366; min_loc[49][1] = 11'd238;
        min_loc[50][0] = 11'd380; min_loc[50][1] = 11'd210;
        min_loc[51][0] = 11'd397; min_loc[51][1] = 11'd184;
        min_loc[52][0] = 11'd417; min_loc[52][1] = 11'd159;
        min_loc[53][0] = 11'd439; min_loc[53][1] = 11'd137;
        min_loc[54][0] = 11'd464; min_loc[54][1] = 11'd117;
        min_loc[55][0] = 11'd490; min_loc[55][1] = 11'd100;
        min_loc[56][0] = 11'd518; min_loc[56][1] = 11'd86;
        min_loc[57][0] = 11'd547; min_loc[57][1] = 11'd75;
        min_loc[58][0] = 11'd578; min_loc[58][1] = 11'd67;
        min_loc[59][0] = 11'd609; min_loc[59][1] = 11'd62;
    end
    
    // Synchronize/stabilize the minute & hour button
    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            min_sync0 <= 0;
            hour_sync0 <= 0;
            min_sync1<= 0;
            hour_sync1 <= 0;
        end else begin
            min_sync0 <= set_minute;
            hour_sync0 <= set_hour;
            min_sync1<= min_sync0;
            hour_sync1 <= hour_sync0;
        end
    end
    
    /*
    
    // Accept a single minute button press and reject debounce for 0.5 Seconds
    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            min_lock <= 0;
            min_timer <= 0;
            min_btn_cnt <= 0;
        end else begin
            if (!min_lock) begin
                if (min_sync1) begin
                    min_lock <= 1;
                    min_timer <= 0;
                    if (min_btn_cnt == 6'd59) begin
                        min_btn_cnt <= 0;
                    end else begin
                        min_btn_cnt <= min_btn_cnt + 1;
                    end                 
                end
            end else begin
                if (min_timer >= HALF_CLK_FREQ - 1) begin
                    if (!min_sync1) begin
                        min_lock <= 0;
                    end
                end else begin
                    min_timer <= min_timer + 1;
                end
            end   
        end    
    end
    
    // Accept a single hour button press and reject debounce for 0.5 Seconds
    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            hour_lock <= 0;
            hour_timer <= 0;
            hour_btn_cnt <= 0;
        end else begin
            if (!hour_lock) begin
                if (hour_sync1) begin
                    hour_lock <= 1;
                    hour_timer <= 0;
                    if (hour_btn_cnt == 4'd11) begin
                        hour_btn_cnt <= 0;
                    end else begin
                        hour_btn_cnt <= hour_btn_cnt + 1;
                    end                 
                end
            end else begin
                if (hour_timer >= HALF_CLK_FREQ - 1) begin
                    if (!hour_sync1) begin
                        hour_lock <= 0;
                    end
                end else begin
                    hour_timer <= hour_timer + 1;
                end
            end   
        end        
    end
    
    */
    // Setting couters for minutes and hours
    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            timer <= 0;
            min_btn_cnt <= 0;
            hour_btn_cnt <= 0;
        end else begin
            if (timer >= ONE_MINUTE - 1) begin
                timer <= 0;
                if (min_btn_cnt >= 6'd59) begin
                    min_btn_cnt <= 0;
                    if (hour_btn_cnt >= 6'd59) begin
                        hour_btn_cnt <= 0;
                    end else begin    
                        hour_btn_cnt <= hour_btn_cnt + 1;
                    end
                   
                end else if (min_btn_cnt == 11 ||
                             min_btn_cnt == 23 ||
                             min_btn_cnt == 35 ||
                             min_btn_cnt == 47) begin
                        hour_btn_cnt <= hour_btn_cnt + 1;         
                        min_btn_cnt <= min_btn_cnt + 1;             
                end else begin
                    min_btn_cnt <= min_btn_cnt + 1;
                end
            end else begin
                timer <= timer + 1;
            end    
        end
    end
        
    // Counter Loop, counts across H and V Pixels
    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            h_cnt <= 0;
            v_cnt <= 0;
        end else begin
            if (h_cnt == (H_TOT-1) && v_cnt == (V_TOT-1)) begin
                h_cnt <= 0;
                v_cnt <= 0;
            end else if (h_cnt == (H_TOT-1)) begin
                h_cnt <= 0;
                v_cnt <= v_cnt + 1;
            end else begin
                h_cnt <= h_cnt + 1;
            end
        end        
    end
    
    // Determine Video Data Enable and if the horizontal & vertical counters are within their Sync Pulse
    assign vid_pVDE = !rst && (h_cnt < H_ACT && v_cnt < V_ACT);
    assign vid_pHSync = !rst && (h_cnt >= (H_ACT + H_FRO) && h_cnt < (H_ACT + H_FRO + H_SYN));
    assign vid_pVSync = !rst && (v_cnt >= (V_ACT + V_FRO) && v_cnt < (V_ACT + V_FRO + V_SYN));
    
    // Loop for setting RGB data, Pattern Generator!
    always @(*) begin
        red = 0;
        green = 0;
        blue = 0;
        hour_marker_pixel = 0;
        hour_hand_pixel = 0;
        min_hand_pixel = 0;
        if (vid_pVDE) begin
            for (i = 0; i < 12; i = i +1) begin
                if((h_cnt < (hour_loc[i][0] + 10) && 
                   (h_cnt >= (hour_loc[i][0] - 10))) &&
                   (v_cnt < (hour_loc[i][1] + 10) &&
                   (v_cnt >= (hour_loc[i][1] - 10)))) begin
                    hour_marker_pixel = 1'b1;
                end                 
            end
            min_dx = min_loc[min_btn_cnt][0] - 640;
            min_dy = min_loc[min_btn_cnt][1] - 360;
            min_qx = h_cnt - 640;
            min_qy = v_cnt - 360; 
            min_cross = (min_qx * min_dy) - (min_qy * min_dx);
            min_dot = (min_qx * min_dx) + (min_qy * min_dy);
            min_length = (min_dx * min_dx) + (min_dy * min_dy);
            if (min_cross < 0) begin
                min_cross = -min_cross;
            end    
            if (min_cross <= 450 && min_dot >= 0 && min_dot <= min_length) begin
                min_hand_pixel = 1'b1;
            end
            hour_dx = min_loc[hour_btn_cnt][0] - 640;
            hour_dy = min_loc[hour_btn_cnt][1] - 360;
            hour_qx = h_cnt - 640;
            hour_qy = v_cnt - 360; 
            hour_cross = (hour_qx * hour_dy) - (hour_qy * hour_dx);
            hour_dot = (hour_qx * hour_dx) + (hour_qy * hour_dy);
            hour_length = (hour_dx * hour_dx) + (hour_dy * hour_dy);
            if (hour_cross < 0) begin
                hour_cross = -hour_cross;
            end    
            if (hour_cross <= 900 && hour_dot >= 0 && hour_dot <= hour_length) begin
                hour_hand_pixel = 1'b1;
            end
            // hardcoded line test///////////////////////////////////////////////////////////////////////////////////////////
            /*
            dx = min_loc[min_btn_cnt][0] - 640;
            dy = min_loc[min_btn_cnt][1] - 360;
            qx = h_cnt - 640;
            qy = v_cnt - 360; 
            cross = (qx * dy) - (qy * dx);
            dot = (qx * dx) + (qy * dy);
            length = (dx * dx) + (dy * dy);
            if (cross < 0) begin
                cross = -cross;
            end    
            if (cross <= 900 && dot >= 0 && dot <= length) begin
                hour_hand_pixel = 1'b1;
            end
            */
            // hardcoded line test///////////////////////////////////////////////////////////////////////////////////////////
            if ( min_hand_pixel) begin
                red = 8'hff;
                green = 8'h0;
                blue = 8'h0;
            end  else if (hour_marker_pixel || hour_hand_pixel) begin
                red = 8'hff;
                green = 8'hff;
                blue = 8'hff;
            end  
                
        end
        vid_Data [23:16] = red;     // Channel 2
        vid_Data [15:8] = blue;     // Channel 0
        vid_Data [7:0] = green;     // Channel 1
    end   
endmodule
