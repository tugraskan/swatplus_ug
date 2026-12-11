      subroutine wallo_pou_deliv (ipou)
      
      use water_allocation_module
      use conditional_module
      use hydrograph_module
      use hru_module
      use time_module
      use sd_channel_module
      use plant_module
      use plant_data_module
      use constituent_mass_module
      use organic_mineral_mass_module
      use soil_module
      use basin_module, only: bsn_cc
      
      implicit none 

      integer, intent (in) :: ipou          !place of use number
      integer :: ipodu = 0                  !place of use daily duty number
      integer :: ipor = 0                   !point of receiving object number
      integer :: iob = 0                    !POD object number
      integer :: icha = 0                   !channel object number
      integer :: ird = 0                    !irrigation district number
      integer :: j = 0                      !hru number for irrigation
      integer :: jj = 0                     !
      integer :: id = 0                     !decision table id
      integer :: irdb = 0                   !irrigation farm/district number
      real :: water_avail = 0.      !m3     |water still available for irrigating each hru
      real :: deliv = 0.            !m3     |total water delivered to irrigation use
      real :: rto = 0.              !ratio  |ratio of delivered vs amount in delivery object
      real :: area_rto = 0.         !1/ha   |fraction of available nutrient mass per hectare
    
      !! iob is the POU number to deliver - irr delivers to all hrus with a demand
      iob = pou(ipou)%typ_num
          select case (pou(ipou)%typ)
          !! irrigation transfer - set amount applied and runoff
          !! irrig(j)%demand,irrig(j)%applied, and irrig(j)%runoff are set in "irr_demand" action
          case ("irr")
            deliv = 0.
            pou(ipou)%demand = 0.
            wallo_avail = poud_om(ipou)%pods
            !! irrigate hru if amount water is available
            do ird = 1, pou(ipou)%irr%hru_num
                j = pou(ipou)%irr%hru(ird)
                !! keep the earlier user's irrigation on this field
                if (wallo_delivered(j)) cycle
                id = pou(ipou)%irr%dtbl_num(ird)
                d_tbl => dtbl_lum(id)
                call conditions (j, id)
                !! irrig(j)%demand, applied, runoff (from decision table) for each hru
                call actions (j, iob, id)
                pou(ipou)%demand = pou(ipou)%demand + irrig(j)%demand
            
              !! keep the daily duty limit and deliver any usable supply
              if (pou(ipou)%demand < pou(ipou)%rate_max * 86400. .and.                 &
                  wallo_avail%flo > 0. .and. irrig(j)%demand > 1.e-6) then

                !! keep the full request in pou(ipou)%demand for output
                water_avail = Min(irrig(j)%demand, wallo_avail%flo)
                rto = water_avail / irrig(j)%demand
                irrig(j)%applied = rto * irrig(j)%applied
                irrig(j)%runoff = rto * irrig(j)%runoff
                irrig(j)%demand = water_avail

                !! keep sum of amount delivered (m3) for outputting
                deliv = deliv + irrig(j)%demand
                wallo_delivered(j) = .true.
                
                !! reset days since last irrigation
                pcom(j)%days_irr = 1
               
                !! add this field's share of the available nutrients to the top soil layer
                rto = irrig(j)%demand / wallo_avail%flo
                area_rto = rto / hru(j)%area_ha
                soil1(j)%mn(1)%no3 = soil1(j)%mn(1)%no3 + area_rto * wallo_avail%no3
                soil1(j)%mn(1)%nh4 = soil1(j)%mn(1)%nh4 + area_rto * wallo_avail%nh3
                soil1(j)%mp(1)%lab = soil1(j)%mp(1)%lab + area_rto * wallo_avail%solp
                soil1(j)%tot(1)%n = soil1(j)%tot(1)%n + area_rto * wallo_avail%orgn
                soil1(j)%tot(1)%p = soil1(j)%tot(1)%p + area_rto * wallo_avail%sedp
                if (bsn_cc%cswat == 0) then
                  soil1(j)%hact(1)%n = soil1(j)%hact(1)%n + area_rto * wallo_avail%orgn
                  soil1(j)%hact(1)%p = soil1(j)%hact(1)%p + area_rto * wallo_avail%sedp
                else if (bsn_cc%cswat == 2) then
                  soil1(j)%hs(1)%n = soil1(j)%hs(1)%n + area_rto * wallo_avail%orgn
                  soil1(j)%hs(1)%p = soil1(j)%hs(1)%p + area_rto * wallo_avail%sedp
                end if

                !! keep the remaining water and mass available for the next field
                water_avail = wallo_avail%flo - irrig(j)%demand
                wallo_avail = (1. - rto) * wallo_avail
                wallo_avail%flo = water_avail
                  
                !! rtb salt: irrigation salt mass accounting
                !if(cs_db%num_salts > 0) then
                !  jj = itrn !to avoid a compiler warning
                !  call salt_irrig(iwallo,jj,j)
                !endif
                  
                !!rtb cs: irrigation constituent mass accounting
                !if(cs_db%num_cs > 0) then
                !  jj = itrn !to avoid a compiler warning
                !  call cs_irrig(iwallo,jj,j)
                !endif
              
                !! add irrigation to yearly sum for dtbl conditioning jga6-25
                hru(j)%irr_yr = hru(j)%irr_yr + irrig(j)%applied
            
                if (pco%mgtout == "y") then
                  write (2612, *) j, time%yrc, time%mo, time%day_mo, "WATER ALLO", "IRRIGATE", phubase(j),  &
                       pcom(j)%plcur(1)%phuacc, soil(j)%sw, pl_mass(j)%tot(1)%m, pl_mass(j)%abg_rsd_tot%m,      &
                       sol_sumno3(j), sol_sumsolp(j), irrig(j)%applied
                end if
              else 
                !! zero irrigation data if water is not available
                irrig(j)%runoff = 0.
                irrig(j)%applied = 0.
                irrig(j)%eff = 0.
                irrig(j)%demand = 0.
              end if
              
            end do     !ird loop

            !! report actual delivery even when all fields were already served
            poud_met(ipou)%duty_tot%duty = pou(ipou)%demand
            poud_met(ipou)%duty_tot%deliv = deliv
            poud_om(ipou)%pors = wallo_avail
            
            !! divert flow into the channel in sd_channel_control3
            case ("cha")
              icha = sd_ch(iob)%obj_no
              ob(icha)%trans = ob(icha)%trans + poud_om(ipou)%pods
            
            case ("res")
              !! reservoir transfer - maintain reservoir levels at a specified level or required transfer
                res(iob) = res(iob) + poud_om(ipou)%pods
            
            case ("aqu")
              !! aquifer transfer - maintain aquifer levels at a specified level or required transfer
              aqu(iob) = aqu(iob) + poud_om(ipou)%pods
              !! calculate water table depth
              
            case ("wtp")
              if (pou(ipou)%pods > 0) then
                !! wastewater treatment 
                wtp_om_stor(iob) = wtp_om_stor(iob) + poud_om(ipou)%pods
                !! compute outflow and concentrations
                call wallo_treatment (ipou)
              end if
              
            case ("use")
              if (pou(ipou)%pods > 0) then
                !! water use (domestic, industrial, commercial) 
                wuse_om_stor(iob) = wuse_om_stor(iob) + poud_om(ipou)%pods
                !! compute outflow and concentrations
                call wallo_use (ipou)
              end if
              
            case ("wtow")
              !! water tower storage - doesn't change concentrations or compute outflow
              wtow_om_stor(iob) = wtow_om_stor(iob) + poud_om(ipou)%pods
           
            case ("can")
              !! canal storage - compute outflow - change concentrations?
              canal_om_stor(iob) = canal_om_stor(iob) + poud_om(ipou)%pods
              !! compute losses - evap and seepage, and outflow
              call wallo_canal (iob)
              
            case ("orcv")
              !! outside receiving object
              orcv_om(iob) = orcv_om(iob) + poud_om(ipou)%pods
           
            end select
            
      return
      end subroutine wallo_pou_deliv
