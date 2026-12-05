package simulations.small_topo;

import inet.networklayer.configurator.ipv4.Ipv4NetworkConfigurator;
import inet.node.bgp.BgpRouter;
import inet.node.ethernet.Eth100M;
import inet.node.inet.StandardHost;
import inet.visualizer.canvas.integrated.IntegratedCanvasVisualizer;

network SmallTopo
{
    @display("bgb=900,450");
    submodules:
        configurator: Ipv4NetworkConfigurator { @display("p=70,60"); }
        visualizer: IntegratedCanvasVisualizer { @display("p=70,130"); }

        srcHost: StandardHost { @display("p=90,240"); }

        // AS 65001 (OSPF Area 0 + iBGP / Sinirda eBGP)
        R1_A1: BgpRouter { @display("p=200,240"); }
        R1_C1: BgpRouter { @display("p=300,320"); }
        R1_B1: BgpRouter { @display("p=380,160"); }
        R1_B2: BgpRouter { @display("p=380,320"); }

        // AS 65002 (OSPF Area 0 + iBGP / Sinirda eBGP)
        R2_B1: BgpRouter { @display("p=520,160"); }
        R2_B2: BgpRouter { @display("p=520,320"); }
        R2_C1: BgpRouter { @display("p=600,320"); }
        R2_A1: BgpRouter { @display("p=700,240"); }

        dstHost: StandardHost { @display("p=810,240"); }

    connections:
        // AS 65001
        srcHost.ethg++ <--> Eth100M <--> R1_A1.ethg++;
        R1_A1.ethg++   <--> Eth100M <--> R1_B1.ethg++;
        R1_A1.ethg++   <--> Eth100M <--> R1_C1.ethg++;
        R1_C1.ethg++   <--> Eth100M <--> R1_B1.ethg++;
        R1_C1.ethg++   <--> Eth100M <--> R1_B2.ethg++;
        R1_B1.ethg++   <--> Eth100M <--> R1_B2.ethg++;

        // AS 65002
        dstHost.ethg++ <--> Eth100M <--> R2_A1.ethg++;
        R2_A1.ethg++   <--> Eth100M <--> R2_B1.ethg++;
        R2_A1.ethg++   <--> Eth100M <--> R2_C1.ethg++;
        R2_C1.ethg++   <--> Eth100M <--> R2_B1.ethg++;
        R2_C1.ethg++   <--> Eth100M <--> R2_B2.ethg++;
        R2_B1.ethg++   <--> Eth100M <--> R2_B2.ethg++;

        // eBGP Baglantilari
        R1_B1.ethg++   <--> Eth100M <--> R2_B1.ethg++;
        R1_B2.ethg++   <--> Eth100M <--> R2_B2.ethg++;
}
